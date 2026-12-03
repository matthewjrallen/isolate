import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func renderIcon(pixels: Int) -> CGImage {
    let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    let scale = CGFloat(pixels) / 1024
    context.scaleBy(x: scale, y: scale)

    let plate = CGRect(x: 104, y: 104, width: 816, height: 816)
    let background = CGPath(roundedRect: plate, cornerWidth: 188, cornerHeight: 188, transform: nil)
    let gradient = CGGradient(colorsSpace: space, colors: [
        CGColor(red: 0.14, green: 0.30, blue: 0.34, alpha: 1),
        CGColor(red: 0.06, green: 0.12, blue: 0.18, alpha: 1),
    ] as CFArray, locations: nil)!

    context.setShadow(offset: CGSize(width: 0, height: -14), blur: 24, color: CGColor(gray: 0, alpha: 0.3))
    context.addPath(background)
    context.setFillColor(CGColor(red: 0.06, green: 0.12, blue: 0.18, alpha: 1))
    context.fillPath()
    context.setShadow(offset: .zero, blur: 0, color: nil)
    context.addPath(background)
    context.clip()
    context.drawLinearGradient(gradient, start: CGPoint(x: 240, y: 920), end: CGPoint(x: 780, y: 104), options: [])

    let mint = CGColor(red: 0.79, green: 1, blue: 0.90, alpha: 1)
    context.setStrokeColor(mint.copy(alpha: 0.35)!)
    context.setLineWidth(39)
    context.setLineCap(.round)
    for direction in [-1.0, 1.0] {
        for side in [-1.0, 1.0] {
            let x = 512 + 241 * side
            let y = 512 + 241 * direction
            context.move(to: CGPoint(x: x - 91 * side, y: y))
            context.addLine(to: CGPoint(x: x, y: y))
            context.addLine(to: CGPoint(x: x, y: y - 91 * direction))
        }
    }
    context.setLineJoin(.round)
    context.strokePath()

    let window = CGRect(x: 350, y: 365, width: 324, height: 294)
    context.setStrokeColor(mint)
    context.setLineWidth(39)
    context.addPath(CGPath(roundedRect: window, cornerWidth: 41, cornerHeight: 41, transform: nil))
    context.strokePath()
    context.move(to: CGPoint(x: window.minX, y: 565))
    context.addLine(to: CGPoint(x: window.maxX, y: 565))
    context.strokePath()
    return context.makeImage()!
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let suffix = scale == 2 ? "@2x" : ""
        let url = directory.appendingPathComponent("icon_\(points)x\(points)\(suffix).png")
        guard let output = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            fatalError("Could not create \(url.path)")
        }
        CGImageDestinationAddImage(output, renderIcon(pixels: points * scale), nil)
        guard CGImageDestinationFinalize(output) else { fatalError("Could not save \(url.path)") }
    }
}
