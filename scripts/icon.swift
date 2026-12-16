import CoreGraphics
import Foundation
import ImageIO

// Build-time vector mark. Drawing the three jamo directly avoids any font
// or display dependency. No application or accessibility session is started.
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func render(_ pixels: Int, file: String) {
    let c = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8,
                      bytesPerRow: 0, space: space,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(pixels) / 1024
    c.scaleBy(x: scale, y: scale)
    c.translateBy(x: 0, y: 1024)
    c.scaleBy(x: 1, y: -1)
    let shape = CGPath(roundedRect: CGRect(x: 92, y: 92, width: 840, height: 840),
                       cornerWidth: 201, cornerHeight: 201, transform: nil)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -12 * scale), blur: 22 * scale,
                color: CGColor(red: 0.01, green: 0.07, blue: 0.16, alpha: 0.3))
    c.addPath(shape)
    c.fillPath()
    c.restoreGState()
    c.addPath(shape)
    c.clip()
    let top = CGColor(red: 0.09, green: 0.24, blue: 0.39, alpha: 1)
    let bottom = CGColor(red: 0.025, green: 0.085, blue: 0.18, alpha: 1)
    let gradient = CGGradient(colorsSpace: space, colors: [top, bottom] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(gradient, start: CGPoint(x: 300, y: 100),
                         end: CGPoint(x: 630, y: 940), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    c.setLineCap(.round)
    c.setLineJoin(.round)
    c.setLineWidth(pixels < 32 ? 66 : 59)
    func line(_ points: [CGPoint]) {
        c.beginPath()
        c.addLines(between: points)
        c.strokePath()
    }
    c.setStrokeColor(CGColor(red: 0.98, green: 1, blue: 1, alpha: 1))
    line([CGPoint(x: 343, y: 257), CGPoint(x: 478, y: 257)])
    line([CGPoint(x: 260, y: 353), CGPoint(x: 563, y: 353)])
    c.strokeEllipse(in: CGRect(x: 302, y: 439, width: 216, height: 137))
    line([CGPoint(x: 674, y: 248), CGPoint(x: 674, y: 618)])
    line([CGPoint(x: 674, y: 425), CGPoint(x: 786, y: 425)])
    c.setStrokeColor(CGColor(red: 0.49, green: 0.94, blue: 0.84, alpha: 1))
    line([CGPoint(x: 370, y: 677), CGPoint(x: 370, y: 769), CGPoint(x: 695, y: 769)])
    let url = output.appendingPathComponent(file)
    let sink = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(sink, c.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(sink))
}

for side in [16, 32, 128, 256, 512] {
    render(side, file: "icon_\(side)x\(side).png")
    render(side * 2, file: "icon_\(side)x\(side)@2x.png")
}
