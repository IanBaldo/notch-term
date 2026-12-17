import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: red, green: green, blue: blue, alpha: alpha)
}

func drawIcon(in context: CGContext, size: CGFloat) {
    let scale = size / 1024
    context.scaleBy(x: scale, y: scale)

    let bounds = CGRect(x: 0, y: 0, width: 1024, height: 1024)
    let background = CGPath(roundedRect: bounds.insetBy(dx: 24, dy: 24), cornerWidth: 220, cornerHeight: 220, transform: nil)
    context.addPath(background)
    context.clip()

    let colors = [
        color(0.31, 0.23, 0.78),
        color(0.08, 0.13, 0.30)
    ] as CFArray
    let locations: [CGFloat] = [0, 1]
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations)!
    context.drawLinearGradient(gradient, start: CGPoint(x: 170, y: 950), end: CGPoint(x: 850, y: 80), options: [])

    let notch = CGPath(
        roundedRect: CGRect(x: 364, y: 748, width: 296, height: 300),
        cornerWidth: 54,
        cornerHeight: 54,
        transform: nil
    )
    context.addPath(notch)
    context.setFillColor(color(0.035, 0.055, 0.13))
    context.fillPath()

    let panelRect = CGRect(x: 132, y: 190, width: 760, height: 500)
    let panel = CGPath(roundedRect: panelRect, cornerWidth: 78, cornerHeight: 78, transform: nil)
    context.addPath(panel)
    context.setFillColor(color(0.055, 0.09, 0.19, 0.96))
    context.fillPath()
    context.addPath(panel)
    context.setStrokeColor(color(0.78, 0.85, 1, 0.24))
    context.setLineWidth(5)
    context.strokePath()

    context.setFillColor(color(1, 0.43, 0.42))
    context.fillEllipse(in: CGRect(x: 202, y: 612, width: 25, height: 25))
    context.setFillColor(color(1, 0.76, 0.33))
    context.fillEllipse(in: CGRect(x: 246, y: 612, width: 25, height: 25))
    context.setFillColor(color(0.36, 0.88, 0.69))
    context.fillEllipse(in: CGRect(x: 290, y: 612, width: 25, height: 25))

    context.move(to: CGPoint(x: 176, y: 574))
    context.addLine(to: CGPoint(x: 848, y: 574))
    context.setStrokeColor(color(0.78, 0.85, 1, 0.17))
    context.setLineWidth(4)
    context.strokePath()

    context.move(to: CGPoint(x: 362, y: 455))
    context.addLine(to: CGPoint(x: 438, y: 382))
    context.addLine(to: CGPoint(x: 362, y: 309))
    context.setStrokeColor(color(0.45, 0.94, 0.82))
    context.setLineWidth(24)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.strokePath()

    context.move(to: CGPoint(x: 492, y: 309))
    context.addLine(to: CGPoint(x: 614, y: 309))
    context.setStrokeColor(color(0.51, 0.72, 1))
    context.setLineWidth(24)
    context.strokePath()
}

guard CommandLine.arguments.count == 2 else {
    fputs("Usage: generate-icon.swift <output.icns>\n", stderr)
    exit(2)
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let iconsetURL = FileManager.default.temporaryDirectory
    .appendingPathComponent("NotchTerminal-AppIcon-\(UUID().uuidString).iconset", isDirectory: true)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconsetURL) }

let representations: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]

for (pixels, filename) in representations {
    var bitmapInfo = CGBitmapInfo.byteOrder32Big
    bitmapInfo.formUnion(CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue))
    guard let context = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: pixels * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: bitmapInfo.rawValue
    ) else {
        fatalError("Could not create \(pixels)x\(pixels) icon context")
    }

    drawIcon(in: context, size: CGFloat(pixels))
    guard let image = context.makeImage(),
          let destination = CGImageDestinationCreateWithURL(
            iconsetURL.appendingPathComponent(filename) as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
          ) else {
        fatalError("Could not create \(filename)")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        fatalError("Could not write \(filename)")
    }
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetURL.path, "-o", outputURL.path]
try process.run()
process.waitUntilExit()
guard process.terminationStatus == 0 else {
    fatalError("iconutil failed with exit code \(process.terminationStatus)")
}
