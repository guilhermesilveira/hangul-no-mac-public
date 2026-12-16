'use strict';
// Keep the unpacked directory directly usable. Copy an explicit list so local
// test profiles, backups and development dependencies cannot enter a release.
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const manifest = require('../extension/manifest.json');
const { version } = require('../package.json');
assert.equal(manifest.version,version,'Check the extension and package versions');
assert.match(version,/^\d+\.\d+\.\d+$/);
const files = [
  'manifest.json', 'words.js', 'engine.js', 'context.js', 'connection.js', 'worker.js', 'reader.js', 'reader.css', 'ui.css',
  ...['popup','library','demo'].flatMap(name => ['html','js','css'].map(suffix => name + '.' + suffix)),
  ...[16,32,48,128].map(size => 'icons/' + size + '.png')
].sort();
const root = path.resolve(__dirname,'../extension');
const dist = path.resolve(__dirname,'../../dist');
const filename = 'Hangul-na-Web-' + version + '.zip';
const stage = fs.mkdtempSync(path.join(os.tmpdir(), 'hangul-web-release-'));
const zipped = path.join(stage,filename);
const options = {cwd:stage,env:{...process.env,TZ:'UTC',COPYFILE_DISABLE:'1'},encoding:'utf8'};
try {
  const stamp = new Date('2000-01-01T00:00:00Z');
  fs.mkdirSync(path.join(stage,'icons'));
  for (const file of files) {
    const source = path.join(root,file), target = path.join(stage,file);
    assert(fs.lstatSync(source).isFile(),file);
    fs.copyFileSync(source,target);
    fs.chmodSync(target,0o644);
    fs.utimesSync(target,stamp,stamp);
  }
  execFileSync('zip',['-X','-9','-q',filename,...files],options);
  execFileSync('unzip',['-tq',filename],options);
  const actual = execFileSync('unzip',['-Z1',filename],options).trim().split(/\r?\n/);
  assert.deepEqual(actual,files);
  const bytes = fs.readFileSync(zipped);
  const hash = crypto.createHash('sha256').update(bytes).digest('hex');
  fs.mkdirSync(dist,{recursive:true});
  fs.writeFileSync(path.join(dist,filename),bytes);
  fs.writeFileSync(path.join(dist,filename + '.sha256'),hash + '  ' + filename + '\n');
  console.log(filename + ' · ' + actual.length + ' files · ' + bytes.length + ' bytes');
  console.log(hash);
} finally {
  fs.rmSync(stage,{recursive:true,force:true});
}
