import AppKit
import ChronoCore

@MainActor
enum MascotMenuBarIcon {
    private static let pointSize: CGFloat = 18
    private static var cache: [MascotType: NSImage] = [:]

    static func image(for mascot: MascotType) -> NSImage {
        if let cached = cache[mascot] {
            return cached
        }
        let rendered = renderIcon(for: mascot)
        cache[mascot] = rendered
        return rendered
    }

    private static func renderIcon(for mascot: MascotType) -> NSImage {
        let image = NSImage(size: NSSize(width: pointSize, height: pointSize))

        for scale in [1, 2] {
            let pixels = Int(pointSize) * scale
            guard let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: pixels,
                pixelsHigh: pixels,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            ) else {
                continue
            }
            rep.size = NSSize(width: pointSize, height: pointSize)

            NSGraphicsContext.saveGraphicsState()
            if let context = NSGraphicsContext(bitmapImageRep: rep) {
                NSGraphicsContext.current = context
                context.imageInterpolation = .high
                context.compositingOperation = .copy
                NSColor.clear.setFill()
                NSBezierPath(rect: NSRect(x: 0, y: 0, width: pointSize, height: pointSize)).fill()
                context.compositingOperation = .sourceOver

                switch mascot {
                case .cat:
                    drawCatSilhouette(in: context)
                case .sprout:
                    drawSproutSilhouette(in: context)
                case .owl:
                    drawOwlSilhouette(in: context)
                case .tomato:
                    drawTomatoSilhouette(in: context)
                }

                context.flushGraphicsState()
            }
            NSGraphicsContext.restoreGraphicsState()

            image.addRepresentation(rep)
        }

        image.isTemplate = true
        image.accessibilityDescription = mascot.displayName
        return image
    }

    private static func punchOutFill(_ path: NSBezierPath, in context: NSGraphicsContext) {
        let previous = context.compositingOperation
        context.compositingOperation = .clear
        NSColor.black.setFill()
        path.fill()
        context.compositingOperation = previous
    }

    private static func punchOutStroke(_ path: NSBezierPath, width: CGFloat, in context: NSGraphicsContext) {
        let previous = context.compositingOperation
        context.compositingOperation = .clear
        NSColor.black.setStroke()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
        context.compositingOperation = previous
    }

    private static func drawCatSilhouette(in context: NSGraphicsContext) {
        NSColor.black.setFill()

        let head = NSBezierPath(ovalIn: NSRect(x: 2.8, y: 2.2, width: 12.4, height: 10.0))
        head.fill()

        let leftEar = NSBezierPath()
        leftEar.move(to: NSPoint(x: 3.3, y: 9.0))
        leftEar.line(to: NSPoint(x: 3.9, y: 15.6))
        leftEar.curve(
            to: NSPoint(x: 5.0, y: 15.6),
            controlPoint1: NSPoint(x: 4.1, y: 16.0),
            controlPoint2: NSPoint(x: 4.7, y: 16.0)
        )
        leftEar.line(to: NSPoint(x: 7.9, y: 11.4))
        leftEar.close()
        leftEar.fill()

        let rightEar = NSBezierPath()
        rightEar.move(to: NSPoint(x: 14.7, y: 9.0))
        rightEar.line(to: NSPoint(x: 14.1, y: 15.6))
        rightEar.curve(
            to: NSPoint(x: 13.0, y: 15.6),
            controlPoint1: NSPoint(x: 13.9, y: 16.0),
            controlPoint2: NSPoint(x: 13.3, y: 16.0)
        )
        rightEar.line(to: NSPoint(x: 10.1, y: 11.4))
        rightEar.close()
        rightEar.fill()

        let leftEye = NSBezierPath(ovalIn: NSRect(x: 5.3, y: 6.4, width: 2.1, height: 2.3))
        let rightEye = NSBezierPath(ovalIn: NSRect(x: 10.6, y: 6.4, width: 2.1, height: 2.3))
        punchOutFill(leftEye, in: context)
        punchOutFill(rightEye, in: context)

        let nose = NSBezierPath()
        nose.move(to: NSPoint(x: 8.1, y: 5.7))
        nose.line(to: NSPoint(x: 9.9, y: 5.7))
        nose.line(to: NSPoint(x: 9.0, y: 4.5))
        nose.close()
        punchOutFill(nose, in: context)

        let smile = NSBezierPath()
        smile.move(to: NSPoint(x: 7.1, y: 4.2))
        smile.curve(
            to: NSPoint(x: 9.0, y: 4.4),
            controlPoint1: NSPoint(x: 7.5, y: 3.4),
            controlPoint2: NSPoint(x: 8.6, y: 3.4)
        )
        smile.curve(
            to: NSPoint(x: 10.9, y: 4.2),
            controlPoint1: NSPoint(x: 9.4, y: 3.4),
            controlPoint2: NSPoint(x: 10.5, y: 3.4)
        )
        punchOutStroke(smile, width: 0.75, in: context)
    }

    private static func drawSproutSilhouette(in context: NSGraphicsContext) {
        NSColor.black.setFill()
        NSColor.black.setStroke()

        // Pot body
        let pot = NSBezierPath()
        pot.move(to: NSPoint(x: 5.3, y: 5.6))
        pot.line(to: NSPoint(x: 6.3, y: 2.0))
        pot.line(to: NSPoint(x: 11.7, y: 2.0))
        pot.line(to: NSPoint(x: 12.7, y: 5.6))
        pot.close()
        pot.fill()

        // Pot rim
        let rim = NSBezierPath(roundedRect: NSRect(x: 4.5, y: 5.9, width: 9.0, height: 1.7), xRadius: 0.7, yRadius: 0.7)
        rim.fill()

        // Stem
        let stem = NSBezierPath()
        stem.move(to: NSPoint(x: 9.0, y: 7.4))
        stem.curve(
            to: NSPoint(x: 9.0, y: 12.6),
            controlPoint1: NSPoint(x: 9.0, y: 9.2),
            controlPoint2: NSPoint(x: 9.0, y: 10.8)
        )
        stem.lineWidth = 1.65
        stem.lineCapStyle = .round
        stem.stroke()

        // Left leaf
        let leftLeaf = NSBezierPath()
        leftLeaf.move(to: NSPoint(x: 0.0, y: 0.0))
        leftLeaf.curve(
            to: NSPoint(x: -5.4, y: 3.2),
            controlPoint1: NSPoint(x: -2.2, y: -0.4),
            controlPoint2: NSPoint(x: -4.4, y: 1.0)
        )
        leftLeaf.curve(
            to: NSPoint(x: 0.0, y: 0.0),
            controlPoint1: NSPoint(x: -4.4, y: 3.6),
            controlPoint2: NSPoint(x: -1.6, y: 2.8)
        )
        leftLeaf.close()
        var leftTransform = AffineTransform()
        leftTransform.translate(x: 8.6, y: 10.5)
        leftLeaf.transform(using: leftTransform)
        leftLeaf.fill()

        // Right leaf
        let rightLeaf = NSBezierPath()
        rightLeaf.move(to: NSPoint(x: 0.0, y: 0.0))
        rightLeaf.curve(
            to: NSPoint(x: 5.6, y: 3.5),
            controlPoint1: NSPoint(x: 2.3, y: -0.3),
            controlPoint2: NSPoint(x: 4.5, y: 1.2)
        )
        rightLeaf.curve(
            to: NSPoint(x: 0.0, y: 0.0),
            controlPoint1: NSPoint(x: 4.4, y: 3.9),
            controlPoint2: NSPoint(x: 1.6, y: 3.0)
        )
        rightLeaf.close()
        var rightTransform = AffineTransform()
        rightTransform.translate(x: 9.4, y: 11.4)
        rightLeaf.transform(using: rightTransform)
        rightLeaf.fill()

        // Tiny center gap inside pot rim for visual crispness
        let rimDivider = NSBezierPath()
        rimDivider.move(to: NSPoint(x: 4.7, y: 5.75))
        rimDivider.line(to: NSPoint(x: 13.3, y: 5.75))
        punchOutStroke(rimDivider, width: 0.55, in: context)
    }

    private static func drawOwlSilhouette(in context: NSGraphicsContext) {
        NSColor.black.setFill()
        NSColor.black.setStroke()

        // Subtle branch perch
        let branch = NSBezierPath(roundedRect: NSRect(x: 2.5, y: 1.8, width: 13.0, height: 1.25), xRadius: 0.6, yRadius: 0.6)
        branch.fill()

        // Owl body
        let body = NSBezierPath(ovalIn: NSRect(x: 3.7, y: 2.8, width: 10.6, height: 11.6))
        body.fill()

        // Ear tufts
        let leftTuft = NSBezierPath()
        leftTuft.move(to: NSPoint(x: 4.4, y: 11.8))
        leftTuft.line(to: NSPoint(x: 4.0, y: 15.6))
        leftTuft.line(to: NSPoint(x: 7.4, y: 13.2))
        leftTuft.close()
        leftTuft.fill()

        let rightTuft = NSBezierPath()
        rightTuft.move(to: NSPoint(x: 13.6, y: 11.8))
        rightTuft.line(to: NSPoint(x: 14.0, y: 15.6))
        rightTuft.line(to: NSPoint(x: 10.6, y: 13.2))
        rightTuft.close()
        rightTuft.fill()

        // Punch out wide owl eyes, then add crisp pupils
        let leftEye = NSBezierPath(ovalIn: NSRect(x: 4.8, y: 8.6, width: 3.9, height: 3.9))
        let rightEye = NSBezierPath(ovalIn: NSRect(x: 9.3, y: 8.6, width: 3.9, height: 3.9))
        punchOutFill(leftEye, in: context)
        punchOutFill(rightEye, in: context)

        NSColor.black.setFill()
        NSBezierPath(ovalIn: NSRect(x: 5.95, y: 9.75, width: 1.6, height: 1.6)).fill()
        NSBezierPath(ovalIn: NSRect(x: 10.45, y: 9.75, width: 1.6, height: 1.6)).fill()

        // Punch out triangular beak
        let beak = NSBezierPath()
        beak.move(to: NSPoint(x: 8.0, y: 8.7))
        beak.line(to: NSPoint(x: 10.0, y: 8.7))
        beak.line(to: NSPoint(x: 9.0, y: 6.8))
        beak.close()
        punchOutFill(beak, in: context)

        // Subtle wing arc lines on belly
        let belly = NSBezierPath()
        belly.move(to: NSPoint(x: 6.0, y: 6.6))
        belly.curve(
            to: NSPoint(x: 7.4, y: 3.7),
            controlPoint1: NSPoint(x: 6.0, y: 5.0),
            controlPoint2: NSPoint(x: 6.5, y: 4.1)
        )
        let rightWing = NSBezierPath()
        rightWing.move(to: NSPoint(x: 12.0, y: 6.6))
        rightWing.curve(
            to: NSPoint(x: 10.6, y: 3.7),
            controlPoint1: NSPoint(x: 12.0, y: 5.0),
            controlPoint2: NSPoint(x: 11.5, y: 4.1)
        )
        punchOutStroke(belly, width: 0.85, in: context)
        punchOutStroke(rightWing, width: 0.85, in: context)
    }

    private static func drawTomatoSilhouette(in context: NSGraphicsContext) {
        NSColor.black.setFill()
        NSColor.black.setStroke()

        // Plump oblate tomato body with slight top dimple
        let body = NSBezierPath()
        body.move(to: NSPoint(x: 9.0, y: 12.1))
        body.curve(
            to: NSPoint(x: 15.6, y: 7.4),
            controlPoint1: NSPoint(x: 12.8, y: 13.4),
            controlPoint2: NSPoint(x: 15.6, y: 10.8)
        )
        body.curve(
            to: NSPoint(x: 9.0, y: 2.0),
            controlPoint1: NSPoint(x: 15.6, y: 3.9),
            controlPoint2: NSPoint(x: 12.8, y: 2.0)
        )
        body.curve(
            to: NSPoint(x: 2.4, y: 7.4),
            controlPoint1: NSPoint(x: 5.2, y: 2.0),
            controlPoint2: NSPoint(x: 2.4, y: 3.9)
        )
        body.curve(
            to: NSPoint(x: 9.0, y: 12.1),
            controlPoint1: NSPoint(x: 2.4, y: 10.8),
            controlPoint2: NSPoint(x: 5.2, y: 13.4)
        )
        body.close()
        body.fill()

        // Separation groove below leafy calyx
        let groove = NSBezierPath()
        groove.move(to: NSPoint(x: 5.5, y: 12.1))
        groove.curve(
            to: NSPoint(x: 12.5, y: 12.1),
            controlPoint1: NSPoint(x: 7.4, y: 11.4),
            controlPoint2: NSPoint(x: 10.6, y: 11.4)
        )
        punchOutStroke(groove, width: 1.0, in: context)

        // Calyx crown leaves
        NSColor.black.setFill()
        let calyx = NSBezierPath()
        calyx.move(to: NSPoint(x: 9.0, y: 13.6))
        calyx.line(to: NSPoint(x: 5.4, y: 14.0))
        calyx.line(to: NSPoint(x: 6.7, y: 12.2))
        calyx.line(to: NSPoint(x: 9.0, y: 12.0))
        calyx.line(to: NSPoint(x: 11.3, y: 12.2))
        calyx.line(to: NSPoint(x: 12.6, y: 14.0))
        calyx.close()
        calyx.fill()

        // Short curved stem
        let stem = NSBezierPath()
        stem.move(to: NSPoint(x: 9.0, y: 13.2))
        stem.curve(
            to: NSPoint(x: 10.3, y: 16.0),
            controlPoint1: NSPoint(x: 9.0, y: 14.6),
            controlPoint2: NSPoint(x: 9.4, y: 15.6)
        )
        stem.lineWidth = 1.4
        stem.lineCapStyle = .round
        stem.stroke()

        // Glossy upper-left highlight crescent
        let gloss = NSBezierPath()
        gloss.move(to: NSPoint(x: 4.8, y: 7.7))
        gloss.curve(
            to: NSPoint(x: 6.7, y: 10.3),
            controlPoint1: NSPoint(x: 4.8, y: 9.0),
            controlPoint2: NSPoint(x: 5.5, y: 9.9)
        )
        punchOutStroke(gloss, width: 1.25, in: context)
    }
}
