import AppKit
import CoreGraphics
import Foundation

enum IconGenerator {
    static func renderIconImage(pixelSize: Int) -> CGImage? {
        let size = CGFloat(pixelSize)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue

        guard let ctx = CGContext(
            data: nil,
            width: pixelSize,
            height: pixelSize,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else { return nil }

        // Flip to Y-down coordinates matching the 180x180 SVG coordinate space
        ctx.translateBy(x: 0, y: size)
        ctx.scaleBy(x: 1, y: -1)
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        // macOS standard icon inset (~8.5% padding so it aligns with Big Sur+ / Sequoia squircles)
        let pad = size * 0.085
        let boxSize = size - pad * 2.0
        let radius = boxSize * 0.225
        let cardRect = CGRect(x: pad, y: pad, width: boxSize, height: boxSize)
        let cardPath = CGPath(roundedRect: cardRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

        // Subtle outer drop shadow for macOS Dock depth
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -size * 0.015),
            blur: size * 0.032,
            color: CGColor(red: 0.12, green: 0.13, blue: 0.24, alpha: 0.26)
        )
        ctx.addPath(cardPath)
        ctx.setFillColor(CGColor(red: 253.0/255.0, green: 253.0/255.0, blue: 1.0, alpha: 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        // Soft white-pearl rounded card gradient background
        ctx.saveGState()
        ctx.addPath(cardPath)
        ctx.clip()
        if let bgGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                CGColor(red: 253.0/255.0, green: 253.0/255.0, blue: 255.0/255.0, alpha: 1.0),
                CGColor(red: 240.0/255.0, green: 241.0/255.0, blue: 250.0/255.0, alpha: 1.0)
            ] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                bgGrad,
                start: CGPoint(x: pad, y: pad),
                end: CGPoint(x: pad + boxSize, y: pad + boxSize),
                options: []
            )
        }
        ctx.restoreGState()

        // Delicate blue-purple gradient border
        ctx.saveGState()
        let borderWidth = max(1.0, size * 0.020)
        let strokeRect = cardRect.insetBy(dx: borderWidth * 0.5, dy: borderWidth * 0.5)
        let strokePath = CGPath(
            roundedRect: strokeRect,
            cornerWidth: max(1, radius - borderWidth * 0.5),
            cornerHeight: max(1, radius - borderWidth * 0.5),
            transform: nil
        )
        ctx.addPath(strokePath)
        ctx.setLineWidth(borderWidth)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        if let borderGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                CGColor(red: 79.0/255.0, green: 172.0/255.0, blue: 254.0/255.0, alpha: 0.65),
                CGColor(red: 155.0/255.0, green: 114.0/255.0, blue: 203.0/255.0, alpha: 0.65)
            ] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                borderGrad,
                start: CGPoint(x: pad, y: pad),
                end: CGPoint(x: pad + boxSize, y: pad + boxSize),
                options: []
            )
        }
        ctx.restoreGState()

        // Antigravity Arch normalized from 180x180 SVG space inside card
        let archScale = (boxSize * 0.92) / 180.0
        let archOriginX = pad + (boxSize - 180.0 * archScale) * 0.5
        let archOriginY = pad + (boxSize - 180.0 * archScale) * 0.5

        let arch = CGMutablePath()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: archOriginX + x * archScale, y: archOriginY + y * archScale)
        }

        arch.move(to: pt(144.248, 149.062))
        arch.addCurve(to: pt(152.685, 140.625), control1: pt(151.748, 154.688), control2: pt(162.998, 150.938))
        arch.addCurve(to: pt(89.8727, 28.125), control1: pt(121.748, 110.625), control2: pt(128.310, 28.125))
        arch.addCurve(to: pt(27.0602, 140.625), control1: pt(51.4352, 28.125), control2: pt(57.9977, 110.625))
        arch.addCurve(to: pt(35.4977, 149.062), control1: pt(15.8102, 151.875), control2: pt(27.9977, 154.688))
        arch.addCurve(to: pt(89.8727, 94.6875), control1: pt(64.5602, 129.375), control2: pt(62.6852, 94.6875))
        arch.addCurve(to: pt(144.248, 149.062), control1: pt(117.060, 94.6875), control2: pt(115.185, 129.375))
        arch.closeSubpath()

        // Soft nebula glow under arch
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -size * 0.012),
            blur: size * 0.045,
            color: CGColor(red: 123.0/255.0, green: 97.0/255.0, blue: 255.0/255.0, alpha: 0.34)
        )
        ctx.addPath(arch)
        ctx.setFillColor(CGColor(red: 123.0/255.0, green: 97.0/255.0, blue: 255.0/255.0, alpha: 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        // Fill arch with 5-stop Gemini Nebula gradient
        ctx.saveGState()
        ctx.addPath(arch)
        ctx.clip()
        if let nebula = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                CGColor(red: 0.0/255.0, green: 242.0/255.0, blue: 254.0/255.0, alpha: 1.0),
                CGColor(red: 79.0/255.0, green: 172.0/255.0, blue: 254.0/255.0, alpha: 1.0),
                CGColor(red: 123.0/255.0, green: 97.0/255.0, blue: 255.0/255.0, alpha: 1.0),
                CGColor(red: 155.0/255.0, green: 114.0/255.0, blue: 203.0/255.0, alpha: 1.0),
                CGColor(red: 217.0/255.0, green: 101.0/255.0, blue: 112.0/255.0, alpha: 1.0)
            ] as CFArray,
            locations: [0.0, 0.25, 0.52, 0.78, 1.0]
        ) {
            ctx.drawLinearGradient(
                nebula,
                start: CGPoint(x: size * 0.16, y: size * 0.16),
                end: CGPoint(x: size * 0.84, y: size * 0.84),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()

        return ctx.makeImage()
    }

    static func writePNG(_ image: CGImage, to url: URL) throws {
        let rep = NSBitmapImageRep(cgImage: image)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "IconGen", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
        }
        try data.write(to: url)
    }

    static func generateIconset(at iconsetDir: URL) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: iconsetDir.path) {
            try fm.removeItem(at: iconsetDir)
        }
        try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

        let entries: [(String, Int)] = [
            ("icon_16x16.png", 16),
            ("icon_16x16@2x.png", 32),
            ("icon_32x32.png", 32),
            ("icon_32x32@2x.png", 64),
            ("icon_128x128.png", 128),
            ("icon_128x128@2x.png", 256),
            ("icon_256x256.png", 256),
            ("icon_256x256@2x.png", 512),
            ("icon_512x512.png", 512),
            ("icon_512x512@2x.png", 1024)
        ]

        for (filename, px) in entries {
            guard let img = renderIconImage(pixelSize: px) else {
                throw NSError(domain: "IconGen", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to render \(px)px icon"])
            }
            try writePNG(img, to: iconsetDir.appendingPathComponent(filename))
        }
    }
}

let args = CommandLine.arguments
if args.count < 2 {
    fputs("Usage: IconGen <output.icns>\n", stderr)
    exit(1)
}

let outputIcns = URL(fileURLWithPath: args[1])
let tempIconset = FileManager.default.temporaryDirectory
    .appendingPathComponent("AntigravityNeon-\(UUID().uuidString).iconset", isDirectory: true)

do {
    try IconGenerator.generateIconset(at: tempIconset)
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    proc.arguments = ["-c", "icns", tempIconset.path, "-o", outputIcns.path]
    try proc.run()
    proc.waitUntilExit()
    try? FileManager.default.removeItem(at: tempIconset)
    if proc.terminationStatus != 0 {
        fputs("iconutil exited with code \(proc.terminationStatus)\n", stderr)
        exit(proc.terminationStatus)
    }
} catch {
    try? FileManager.default.removeItem(at: tempIconset)
    fputs("IconGen error: \(error.localizedDescription)\n", stderr)
    exit(1)
}
