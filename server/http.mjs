import { createServer } from 'node:http';
import { createHash, timingSafeEqual } from 'node:crypto';
import { checkedRequest, RequestError, translator } from './translator.mjs';

const limit = 24 * 1024;
const digest = value => createHash('sha256').update(value).digest();
function reply(res, status, payload = {}) {
  if (res.destroyed || res.headersSent) return;
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store, private',
    'X-Content-Type-Options': 'nosniff', 'Referrer-Policy': 'no-referrer',
    'Content-Security-Policy': "default-src 'none'; frame-ancestors 'none'",
    ...(status === 401 ? { 'WWW-Authenticate': 'Bearer' } : {}),
    ...(status === 429 ? { 'Retry-After': '5' } : {})
  });
  res.end(JSON.stringify(payload));
}
async function parse(req) {
  const size = Number(req.headers['content-length']);
  if (!Number.isSafeInteger(size) || size < 1 || size > limit) throw new RequestError(413);
  if (!/^application\/json(?:\s*;\s*charset=utf-8)?$/i.test(req.headers['content-type'] || '') ||
      req.headers['content-encoding']) throw new RequestError(415);
  const parts = [];
  for await (const chunk of req) parts.push(chunk);
  try { return JSON.parse(Buffer.concat(parts).toString('utf8')); }
  catch { throw new RequestError(400); }
}
export function api(token, generate) {
  if (typeof token !== 'string' || !/^[A-Za-z0-9._~-]{32,192}$/.test(token)) throw new Error('Token inválido.');
  const secret = digest('Bearer ' + token);
  const translate = translator(generate);
  const server = createServer({ maxHeaderSize: 8192, requestTimeout: 10000, headersTimeout: 8000 }, async (req,res) => {
    try {
      // Permit a standard CORS request from a Chrome extension without
      // requesting network access to every HTTPS site. CORS is not auth.
      if (req.headers['x-forwarded-proto'] && req.headers['x-forwarded-proto'] !== 'https') {
        return reply(res, 403);
      }
      const origin = req.headers.origin;
      if (origin && /^chrome-extension:\/\/[a-p]{32}$/.test(origin)) {
        res.setHeader('Access-Control-Allow-Origin', origin);
        res.setHeader('Vary', 'Origin');
        if (req.method === 'OPTIONS' && ['/v1/check','/v1/translate'].includes(req.url) &&
            req.headers['access-control-request-method'] === 'POST') {
          res.writeHead(204, { 'Access-Control-Allow-Methods':'POST',
            'Access-Control-Allow-Headers':'Authorization, Content-Type', 'Access-Control-Max-Age':'600' });
          return res.end();
        }
      }
      if (!timingSafeEqual(digest(req.headers.authorization || ''), secret)) return reply(res, 401);
      if (req.method !== 'POST' || !['/v1/check', '/v1/translate'].includes(req.url)) return reply(res, 404);
      const body = await parse(req);
      if (req.url === '/v1/check') {
        // A different probe from the warm-up checks actual inference on first use.
        const [sample] = await translate([{source:'en', target:'ko', term:'water', sentence:'I drink water.', heading:''}], true);
        if (!sample) throw new RequestError(503);
        return reply(res, 200, { ok: true, version: 1 });
      }
      const items = checkedRequest(body);
      const translations = await translate(items);
      reply(res, 200, { translations });
    } catch (e) {
      reply(res, e instanceof RequestError ? e.status : 503);
    }
  });
  server.maxConnections = 64;
  server.keepAliveTimeout = 5000;
  server.setTimeout(30000, socket => socket.destroy());
  return server;
}
