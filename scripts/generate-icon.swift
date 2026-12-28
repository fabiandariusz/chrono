#!/usr/bin/env swift

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum IconGenerationError: LocalizedError {
    case contextCreationFailed(Int)
    case gradientCreationFailed
    case imageCreationFailed(Int)
    case destinationCreationFailed(String)
    case imageWriteFailed(String)
    case iconutilFailed(status: Int32, stderr: String)

    var errorDescription: String? {
        switch self {
        case .contextCreationFailed(let size):
            return "Failed to create \(size)x\(size) CoreGraphics bitmap context."
        case .gradientCreationFailed:
            return "Failed to create CoreGraphics background gradient."
        case .imageCreationFailed(let size):
            return "Failed to finalize \(size)x\(size) CGImage."
        case .destinationCreationFailed(let path):
            return "Failed to create PNG image destination at \(path)."
        case .imageWriteFailed(let path):
            return "Failed to write PNG image to \(path)."
        case .iconutilFailed(let status, let stderr):
            if stderr.isEmpty {
                return "/usr/bin/iconutil failed with exit code \(status)."
            }
            return "/usr/bin/iconutil failed with exit code \(status): \(stderr)"
        }
    }
}

private struct IconEntry {
    let filename: String
    let pixelSize: Int
}

private let iconEntries: [IconEntry] = [
    IconEntry(filename: "icon_16x16.png", pixelSize: 16),
    IconEntry(filename: "icon_16x16@2x.png", pixelSize: 32),
    IconEntry(filename: "icon_32x32.png", pixelSize: 32),
    IconEntry(filename: "icon_32x32@2x.png", pixelSize: 64),
    IconEntry(filename: "icon_128x128.png", pixelSize: 128),
    IconEntry(filename: "icon_128x128@2x.png", pixelSize: 256),
    IconEntry(filename: "icon_256x256.png", pixelSize: 256),
    IconEntry(filename: "icon_256x256@2x.png", pixelSize: 512),
    IconEntry(filename: "icon_512x512.png", pixelSize: 512),
    IconEntry(filename: "icon_512x512@2x.png", pixelSize: 1024),
]

private func renderIcon(pixelSize: Int) throws -> CGImage {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    guard let context = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        throw IconGenerationError.contextCreationFailed(pixelSize)
    }

    let canvasRect = CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize)
    context.clear(canvasRect)
    context.setAllowsAntialiasing(true)
    context.setShouldAntialias(true)

    let scale = CGFloat(pixelSize) / 1024.0
    context.scaleBy(x: scale, y: scale)

    // macOS app icon squircle grid bounds (1024x1024 logical canvas)
    let bodyRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let cornerRadius: CGFloat = 185
    let bodyPath = CGPath(
        roundedRect: bodyRect,
        cornerWidth: cornerRadius,
        cornerHeight: cornerRadius,
        transform: nil
    )

    // Palette
    let slateTop = CGColor(srgbRed: 0.149, green: 0.176, blue: 0.220, alpha: 1.0)      // #262D38
    let slateMid = CGColor(srgbRed: 0.102, green: 0.122, blue: 0.157, alpha: 1.0)      // #1A1F28
    let slateBottom = CGColor(srgbRed: 0.067, green: 0.082, blue: 0.106, alpha: 1.0)   // #11151B
    let coral = CGColor(srgbRed: 232.0 / 255.0, green: 93.0 / 255.0, blue: 74.0 / 255.0, alpha: 1.0) // #E85D4A
    let coralGlow = CGColor(srgbRed: 232.0 / 255.0, green: 93.0 / 255.0, blue: 74.0 / 255.0, alpha: 0.35)
    let trackColor = CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.13)
    let offWhite = CGColor(srgbRed: 0.945, green: 0.957, blue: 0.976, alpha: 1.0)      // #F1F4F9
    let secondaryHand = CGColor(srgbRed: 0.945, green: 0.957, blue: 0.976, alpha: 0.55)
    let majorTickColor = CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.58)
    let minorTickColor = CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.24)
    let stemColor = CGColor(srgbRed: 0.878, green: 0.902, blue: 0.933, alpha: 0.90)
    let rimHighlight = CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.14)

    // Drop shadow behind rounded squircle (shadow offset/blur operate in device pixels)
    if pixelSize >= 32 {
        context.saveGState()
        context.setShadow(
            offset: CGSize(width: 0, height: -14.0 * scale),
            blur: 28.0 * scale,
            color: CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.42)
        )
        context.addPath(bodyPath)
        context.setFillColor(slateBottom)
        context.fillPath()
        context.restoreGState()
    }

    // Dark-slate gradient background clipped to squircle
    context.saveGState()
    context.addPath(bodyPath)
    context.clip()

    let bgColors = [slateTop, slateMid, slateBottom] as CFArray
    let bgLocations: [CGFloat] = [0.0, 0.55, 1.0]
    guard let bgGradient = CGGradient(
        colorsSpace: colorSpace,
        colors: bgColors,
        locations: bgLocations
    ) else {
        throw IconGenerationError.gradientCreationFailed
    }
    context.drawLinearGradient(
        bgGradient,
        start: CGPoint(x: 512, y: bodyRect.maxY),
        end: CGPoint(x: 512, y: bodyRect.minY),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )

    // Subtle radial sheen behind the timer dial
    if pixelSize >= 64 {
        let glowColors = [
            CGColor(srgbRed: 0.24, green: 0.29, blue: 0.36, alpha: 0.32),
            CGColor(srgbRed: 0.10, green: 0.12, blue: 0.16, alpha: 0.0),
        ] as CFArray
        let glowLocations: [CGFloat] = [0.0, 1.0]
        if let radialGlow = CGGradient(
            colorsSpace: colorSpace,
            colors: glowColors,
            locations: glowLocations
        ) {
            let glowCenter = CGPoint(x: 512, y: 540)
            context.drawRadialGradient(
                radialGlow,
                startCenter: glowCenter,
                startRadius: 0,
                endCenter: glowCenter,
                endRadius: 420,
                options: []
            )
        }
    }

    // Inner glass rim stroke clipped cleanly inside the squircle edge
    context.addPath(bodyPath)
    context.setStrokeColor(rimHighlight)
    context.setLineWidth(pixelSize <= 32 ? 12.0 : 5.0)
    context.strokePath()
    context.restoreGState()

    // Timer geometry centered slightly low to balance the top stopwatch stem
    let dialCenter = CGPoint(x: 512, y: 486)
    let ringRadius: CGFloat = 228
    let arcWidth: CGFloat = pixelSize <= 32 ? 78.0 : 62.0

    // Minimalist stopwatch stem and crown cap
    let stemNeckRect = CGRect(x: 491, y: dialCenter.y + ringRadius + arcWidth * 0.30, width: 42, height: 60)
    let stemCapRect = CGRect(x: 446, y: stemNeckRect.maxY - 12, width: 132, height: 34)
    context.saveGState()
    context.setFillColor(stemColor)
    context.fill(stemNeckRect)
    let stemCapPath = CGPath(
        roundedRect: stemCapRect,
        cornerWidth: stemCapRect.height / 2.0,
        cornerHeight: stemCapRect.height / 2.0,
        transform: nil
    )
    context.addPath(stemCapPath)
    context.fillPath()
    context.restoreGState()

    // Full circular background track
    context.saveGState()
    context.setStrokeColor(trackColor)
    context.setLineWidth(arcWidth)
    context.addArc(
        center: dialCenter,
        radius: ringRadius,
        startAngle: 0,
        endAngle: 2.0 * .pi,
        clockwise: false
    )
    context.strokePath()
    context.restoreGState()

    // Coral #E85D4A progress arc (~75% elapsed clockwise from 12 o'clock to 9 o'clock)
    context.saveGState()
    if pixelSize >= 64 {
        context.setShadow(offset: .zero, blur: 20.0 * scale, color: coralGlow)
    }
    context.setStrokeColor(coral)
    context.setLineWidth(arcWidth)
    context.setLineCap(.round)
    context.addArc(
        center: dialCenter,
        radius: ringRadius,
        startAngle: .pi / 2.0,
        endAngle: -.pi,
        clockwise: true
    )
    context.strokePath()
    context.restoreGState()

    // Crisp dial tick marks (omitted at 16px/32px to avoid subpixel clutter)
    if pixelSize >= 64 {
        context.saveGState()
        context.setLineCap(.round)
        for index in 0..<12 {
            let isMajor = index % 3 == 0
            if pixelSize < 128 && !isMajor {
                continue
            }
            let angle = (Double.pi / 2.0) - (Double(index) * Double.pi / 6.0)
            let outerR: CGFloat = 170
            let innerR: CGFloat = isMajor ? 142 : 154
            let start = CGPoint(
                x: dialCenter.x + CGFloat(cos(angle)) * innerR,
                y: dialCenter.y + CGFloat(sin(angle)) * innerR
            )
            let end = CGPoint(
                x: dialCenter.x + CGFloat(cos(angle)) * outerR,
                y: dialCenter.y + CGFloat(sin(angle)) * outerR
            )
            context.setStrokeColor(isMajor ? majorTickColor : minorTickColor)
            context.setLineWidth(isMajor ? 14.0 : 8.0)
            context.move(to: start)
            context.addLine(to: end)
            context.strokePath()
        }
        context.restoreGState()
    }

    // Minimalist clock hands: subtle 12 o'clock reference hand + primary 9 o'clock elapsed hand
    context.saveGState()
    context.setLineCap(.round)

    if pixelSize >= 32 {
        context.setStrokeColor(secondaryHand)
        context.setLineWidth(pixelSize <= 32 ? 22.0 : 16.0)
        context.move(to: dialCenter)
        context.addLine(to: CGPoint(x: dialCenter.x, y: dialCenter.y + 88))
        context.strokePath()
    }

    context.setStrokeColor(offWhite)
    context.setLineWidth(pixelSize <= 32 ? 32.0 : 22.0)
    context.move(to: dialCenter)
    context.addLine(to: CGPoint(x: dialCenter.x - 116, y: dialCenter.y))
    context.strokePath()
    context.restoreGState()

    // Center pivot dot
    let outerDotRadius: CGFloat = pixelSize <= 32 ? 34.0 : 26.0
    context.setFillColor(offWhite)
    context.fillEllipse(in: CGRect(
        x: dialCenter.x - outerDotRadius,
        y: dialCenter.y - outerDotRadius,
        width: outerDotRadius * 2.0,
        height: outerDotRadius * 2.0
    ))

    let innerDotRadius: CGFloat = pixelSize <= 32 ? 17.0 : 12.0
    context.setFillColor(coral)
    context.fillEllipse(in: CGRect(
        x: dialCenter.x - innerDotRadius,
        y: dialCenter.y - innerDotRadius,
        width: innerDotRadius * 2.0,
        height: innerDotRadius * 2.0
    ))

    // Subtle crisp dot at the leading edge (9 o'clock) of the progress arc
    if pixelSize >= 64 {
        let tipRadius: CGFloat = 10.5
        let tipCenter = CGPoint(x: dialCenter.x - ringRadius, y: dialCenter.y)
        context.setFillColor(offWhite)
        context.fillEllipse(in: CGRect(
            x: tipCenter.x - tipRadius,
            y: tipCenter.y - tipRadius,
            width: tipRadius * 2.0,
            height: tipRadius * 2.0
        ))
    }

    guard let image = context.makeImage() else {
        throw IconGenerationError.imageCreationFailed(pixelSize)
    }
    return image
}

private func writePNG(_ image: CGImage, to url: URL) throws {
    guard let destination = CGImageDestinationCreateWithURL(
        url as CFURL,
        UTType.png.identifier as CFString,
        1,
        nil
    ) else {
        throw IconGenerationError.destinationCreationFailed(url.path)
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        throw IconGenerationError.imageWriteFailed(url.path)
    }
}

private func run() throws {
    let fileManager = FileManager.default
    let outputArg = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "dist/AppIcon.icns"
    let cwdURL = URL(fileURLWithPath: fileManager.currentDirectoryPath, isDirectory: true)
    let outputURL = URL(fileURLWithPath: outputArg, relativeTo: cwdURL).standardizedFileURL

    try fileManager.createDirectory(
        at: outputURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )

    let tempRoot = fileManager.temporaryDirectory
        .appendingPathComponent("chrono-icon-\(UUID().uuidString)", isDirectory: true)
    let iconsetURL = tempRoot.appendingPathComponent("AppIcon.iconset", isDirectory: true)
    try fileManager.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
    defer {
        try? fileManager.removeItem(at: tempRoot)
    }

    var renderedCache: [Int: CGImage] = [:]
    for entry in iconEntries {
        let image: CGImage
        if let cached = renderedCache[entry.pixelSize] {
            image = cached
        } else {
            let rendered = try renderIcon(pixelSize: entry.pixelSize)
            renderedCache[entry.pixelSize] = rendered
            image = rendered
        }
        let destinationURL = iconsetURL.appendingPathComponent(entry.filename, isDirectory: false)
        try writePNG(image, to: destinationURL)
    }

    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    process.arguments = ["-c", "icns", iconsetURL.path, "-o", outputURL.path]

    let stderrPipe = Pipe()
    process.standardError = stderrPipe

    try process.run()
    let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()

    guard process.terminationStatus == 0 else {
        let stderrText = String(data: stderrData, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        throw IconGenerationError.iconutilFailed(status: process.terminationStatus, stderr: stderrText)
    }
}

do {
    try run()
} catch {
    let message = "error: \(error.localizedDescription)\n"
    FileHandle.standardError.write(Data(message.utf8))
    exit(1)
}
