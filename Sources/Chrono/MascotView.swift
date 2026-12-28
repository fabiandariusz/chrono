import ChronoCore
import SwiftUI

struct MascotView: View {
    let mascot: MascotType
    let state: MascotState
    let accentColor: Color
    var size: CGFloat = 96

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isAnimatedState: Bool {
        switch state {
        case .focusing, .resting, .celebrating:
            return true
        case .idle, .paused:
            return false
        }
    }

    private var stateCategory: String {
        switch state {
        case .idle:
            return "idle"
        case .focusing:
            return "focusing"
        case .paused:
            return "paused"
        case .resting(let phase):
            return "resting-\(phase.rawValue)"
        case .celebrating:
            return "celebrating"
        }
    }

    var body: some View {
        Group {
            if reduceMotion || !isAnimatedState {
                mascotCanvas(time: 0)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: false)) { timeline in
                    mascotCanvas(time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .frame(width: size, height: size)
        .animation(
            reduceMotion ? .easeInOut(duration: 0.25) : .spring(response: 0.35, dampingFraction: 0.78),
            value: stateCategory
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(MascotState.accessibilityDescription(mascot: mascot, state: state))
    }

    private func mascotCanvas(time: Double) -> some View {
        let animate = !reduceMotion && isAnimatedState
        return Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            guard side > 0 else { return }
            let scale = side / 100.0
            let originX = (canvasSize.width - side) * 0.5
            let originY = (canvasSize.height - side) * 0.5

            context.translateBy(x: originX, y: originY)
            context.scaleBy(x: scale, y: scale)

            switch mascot {
            case .cat:
                drawCat(in: &context, time: time, animate: animate)
            case .sprout:
                drawSprout(in: &context, time: time, animate: animate)
            case .owl:
                drawOwl(in: &context, time: time, animate: animate)
            case .tomato:
                drawTomato(in: &context, time: time, animate: animate)
            }
        }
    }

    // MARK: - Shared Drawing Primitives

    private func drawBackdropHalo(
        in context: inout GraphicsContext,
        progress: Double?,
        time: Double,
        animate: Bool,
        isCelebrating: Bool
    ) {
        let center = CGPoint(x: 50, y: 50)
        let pulse: CGFloat = animate ? CGFloat(sin(time * 2.0) * 1.6) : 0
        let haloRadius: CGFloat = (isCelebrating ? 43 : 41) + (isCelebrating ? pulse * 1.1 : pulse * 0.5)
        let haloOpacity: Double = isCelebrating ? 0.18 : 0.11

        var halo = Path()
        halo.addEllipse(in: CGRect(
            x: center.x - haloRadius,
            y: center.y - haloRadius,
            width: haloRadius * 2,
            height: haloRadius * 2
        ))
        context.fill(halo, with: .color(accentColor.opacity(haloOpacity)))

        guard let rawProgress = progress else { return }
        let clamped = MascotState.clampedProgress(rawProgress)
        let ringRadius: CGFloat = 44.5

        var track = Path()
        track.addArc(
            center: center,
            radius: ringRadius,
            startAngle: .degrees(0),
            endAngle: .degrees(360),
            clockwise: false
        )
        context.stroke(
            track,
            with: .color(Color.primary.opacity(0.09)),
            style: StrokeStyle(lineWidth: 2.6, lineCap: .round)
        )

        if clamped > 0.002 {
            var arc = Path()
            arc.addArc(
                center: center,
                radius: ringRadius,
                startAngle: .degrees(-90),
                endAngle: .degrees(-90 + 360 * clamped),
                clockwise: false
            )
            context.stroke(
                arc,
                with: .color(accentColor.opacity(0.9)),
                style: StrokeStyle(lineWidth: 2.8, lineCap: .round)
            )
        }
    }

    private func drawSparkle(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        color: Color,
        opacity: Double
    ) {
        guard radius > 0.2 else { return }
        let inner = radius * 0.28
        var path = Path()
        path.move(to: CGPoint(x: center.x, y: center.y - radius))
        path.addQuadCurve(to: CGPoint(x: center.x + radius, y: center.y), control: CGPoint(x: center.x + inner, y: center.y - inner))
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y + radius), control: CGPoint(x: center.x + inner, y: center.y + inner))
        path.addQuadCurve(to: CGPoint(x: center.x - radius, y: center.y), control: CGPoint(x: center.x - inner, y: center.y + inner))
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y - radius), control: CGPoint(x: center.x - inner, y: center.y - inner))
        path.closeSubpath()
        context.fill(path, with: .color(color.opacity(opacity)))
    }

    private func drawSparkleBurst(
        in context: inout GraphicsContext,
        time: Double,
        animate: Bool
    ) {
        let gold = Color(red: 0.96, green: 0.74, blue: 0.26)
        let spots: [(CGPoint, CGFloat, Color, Double)] = [
            (CGPoint(x: 19, y: 24), 5.6, gold, 0.0),
            (CGPoint(x: 82, y: 22), 5.2, accentColor, 1.1),
            (CGPoint(x: 14, y: 50), 3.6, accentColor, 2.2),
            (CGPoint(x: 86, y: 46), 4.0, gold, 3.0),
            (CGPoint(x: 50, y: 9.0), 3.8, gold, 4.1)
        ]

        for (pt, baseRadius, color, offset) in spots {
            let scale: Double = animate ? (0.68 + 0.36 * abs(sin(time * 3.8 + offset))) : 0.95
            let opacity: Double = animate ? (0.55 + 0.45 * abs(sin(time * 3.8 + offset))) : 0.92
            drawSparkle(in: &context, center: pt, radius: baseRadius * CGFloat(scale), color: color, opacity: opacity)
        }
    }

    private func drawSleepZ(
        in context: inout GraphicsContext,
        origin: CGPoint,
        size zSize: CGFloat,
        color: Color,
        opacity: Double
    ) {
        var zPath = Path()
        zPath.move(to: CGPoint(x: origin.x, y: origin.y))
        zPath.addLine(to: CGPoint(x: origin.x + zSize, y: origin.y))
        zPath.addLine(to: CGPoint(x: origin.x, y: origin.y + zSize * 1.1))
        zPath.addLine(to: CGPoint(x: origin.x + zSize, y: origin.y + zSize * 1.1))
        context.stroke(
            zPath,
            with: .color(color.opacity(opacity)),
            style: StrokeStyle(lineWidth: max(1.6, zSize * 0.24), lineCap: .round, lineJoin: .round)
        )
    }

    private func drawFloatingZzz(
        in context: inout GraphicsContext,
        start: CGPoint,
        time: Double,
        animate: Bool
    ) {
        let baseSizes: [CGFloat] = [5.2, 6.8, 8.2]
        for index in 0..<3 {
            let phase = animate ? (time * 0.55 + Double(index) * 0.33).truncatingRemainder(dividingBy: 1.0) : (0.2 + Double(index) * 0.32)
            let x = start.x + CGFloat(index) * 5.2 + (animate ? CGFloat(sin(phase * Double.pi * 2.0) * 2.2) : 0)
            let y = start.y - CGFloat(phase * 18.0)
            let opacity = animate ? sin(phase * Double.pi) * 0.85 : (0.45 + Double(index) * 0.2)
            drawSleepZ(in: &context, origin: CGPoint(x: x, y: y), size: baseSizes[index], color: accentColor, opacity: opacity)
        }
    }

    private func isBlinking(time: Double, animate: Bool, period: Double = 3.8) -> Bool {
        guard animate else { return false }
        let t = time.truncatingRemainder(dividingBy: period)
        return t > (period - 0.16)
    }

    // MARK: - Cat Mascot

    private func drawCat(in context: inout GraphicsContext, time: Double, animate: Bool) {
        let fur = Color(red: 0.96, green: 0.92, blue: 0.86)
        let furShadow = Color(red: 0.86, green: 0.78, blue: 0.69)
        let outline = Color(red: 0.42, green: 0.34, blue: 0.29)
        let innerEar = Color(red: 0.94, green: 0.68, blue: 0.65)
        let noseColor = Color(red: 0.90, green: 0.55, blue: 0.54)
        let eyeDark = Color(red: 0.19, green: 0.16, blue: 0.15)
        let deskColor = Color(red: 0.72, green: 0.57, blue: 0.44)

        let ringProgress: Double?
        switch state {
        case .focusing(let p), .paused(let p):
            ringProgress = p
        case .idle, .resting, .celebrating:
            ringProgress = nil
        }

        drawBackdropHalo(
            in: &context,
            progress: ringProgress,
            time: time,
            animate: animate,
            isCelebrating: state == .celebrating
        )

        if case .resting = state {
            // Cozy cushion pad
            let cushion = Path(roundedRect: CGRect(x: 19, y: 61, width: 62, height: 18), cornerRadius: 9)
            context.fill(cushion, with: .color(accentColor.opacity(0.24)))
            context.stroke(cushion, with: .color(accentColor.opacity(0.45)), lineWidth: 1.5)

            let breath = animate ? CGFloat(1.0 + 0.032 * sin(time * 1.4)) : 1.0
            context.drawLayer { layer in
                layer.translateBy(x: 50, y: 68)
                layer.scaleBy(x: 1.0 + (breath - 1.0) * 0.45, y: breath)
                layer.translateBy(x: -50, y: -68)

                // Curled body ball
                let curled = Path(ellipseIn: CGRect(x: 25, y: 38, width: 50, height: 32))
                layer.fill(curled, with: .color(fur))
                layer.stroke(curled, with: .color(outline), lineWidth: 2.0)

                // Wrapped tail
                var tail = Path()
                tail.move(to: CGPoint(x: 70, y: 58))
                tail.addCurve(to: CGPoint(x: 42, y: 66), control1: CGPoint(x: 76, y: 70), control2: CGPoint(x: 56, y: 72))
                layer.stroke(tail, with: .color(furShadow), style: StrokeStyle(lineWidth: 6.2, lineCap: .round))
                layer.stroke(tail, with: .color(outline), style: StrokeStyle(lineWidth: 1.7, lineCap: .round))

                // Sleeping head tucked left
                let headRect = CGRect(x: 27, y: 36, width: 30, height: 26)
                let head = Path(ellipseIn: headRect)
                layer.fill(head, with: .color(fur))
                layer.stroke(head, with: .color(outline), lineWidth: 2.0)

                // Relaxed ears
                var lEar = Path()
                lEar.move(to: CGPoint(x: 30, y: 44))
                lEar.addLine(to: CGPoint(x: 27, y: 30))
                lEar.addLine(to: CGPoint(x: 39, y: 38))
                lEar.closeSubpath()
                layer.fill(lEar, with: .color(fur))
                layer.stroke(lEar, with: .color(outline), style: StrokeStyle(lineWidth: 1.8, lineJoin: .round))

                var rEar = Path()
                rEar.move(to: CGPoint(x: 47, y: 38))
                rEar.addLine(to: CGPoint(x: 55, y: 29))
                rEar.addLine(to: CGPoint(x: 56, y: 44))
                rEar.closeSubpath()
                layer.fill(rEar, with: .color(fur))
                layer.stroke(rEar, with: .color(outline), style: StrokeStyle(lineWidth: 1.8, lineJoin: .round))

                // Closed peaceful eyes
                for ex in [36.0, 47.0] {
                    var eye = Path()
                    eye.move(to: CGPoint(x: ex - 3.2, y: 49))
                    eye.addQuadCurve(to: CGPoint(x: ex + 3.2, y: 49), control: CGPoint(x: ex, y: 52.2))
                    layer.stroke(eye, with: .color(eyeDark), style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
                }
            }

            drawFloatingZzz(in: &context, start: CGPoint(x: 62, y: 37), time: time, animate: animate)
            return
        }

        let isCelebrating = state == .celebrating
        let isPaused: Bool = {
            if case .paused = state { return true }
            return false
        }()
        let focusProgress: Double? = {
            switch state {
            case .focusing(let p), .paused(let p): return MascotState.clampedProgress(p)
            default: return nil
            }
        }()

        let jumpOffset: CGFloat = isCelebrating ? (animate ? CGFloat(-abs(sin(time * 5.0)) * 7.5) : -3.5) : 0
        let bobOffset: CGFloat = (state == .idle || isPaused || isCelebrating) ? 0 : (animate ? CGFloat(sin(time * 2.2) * 1.3) : 0)
        let tailWag: Double = isCelebrating ? (animate ? sin(time * 8.0) * 16.0 : 12.0) : (animate ? sin(time * 2.4) * 9.0 : 0.0)

        context.drawLayer { layer in
            layer.translateBy(x: 0, y: jumpOffset + bobOffset)

            // Wagging tail behind body
            layer.drawLayer { tailLayer in
                tailLayer.translateBy(x: 66, y: 69)
                tailLayer.rotate(by: .degrees(tailWag))
                var tail = Path()
                tail.move(to: .zero)
                tail.addCurve(
                    to: CGPoint(x: 13, y: isCelebrating ? -26 : -19),
                    control1: CGPoint(x: 14, y: 1),
                    control2: CGPoint(x: 18, y: -10)
                )
                tailLayer.stroke(tail, with: .color(furShadow), style: StrokeStyle(lineWidth: 6.5, lineCap: .round))
                tailLayer.stroke(tail, with: .color(outline), style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
            }

            // Seated torso
            let body = Path(roundedRect: CGRect(x: 33, y: 50, width: 34, height: 28), cornerRadius: 14)
            layer.fill(body, with: .color(fur))
            layer.stroke(body, with: .color(outline), lineWidth: 2.0)

            // Accent collar ribbon
            var collar = Path()
            collar.move(to: CGPoint(x: 37, y: 54.5))
            collar.addQuadCurve(to: CGPoint(x: 63, y: 54.5), control: CGPoint(x: 50, y: 59))
            layer.stroke(collar, with: .color(accentColor), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))

            // Little bell charm on collar
            let bell = Path(ellipseIn: CGRect(x: 47.4, y: 55.2, width: 5.2, height: 5.2))
            layer.fill(bell, with: .color(Color(red: 0.96, green: 0.78, blue: 0.30)))
            layer.stroke(bell, with: .color(outline), lineWidth: 1.1)

            // Ears
            var leftEar = Path()
            leftEar.move(to: CGPoint(x: 32.5, y: 36))
            leftEar.addLine(to: CGPoint(x: 31.5, y: 19))
            leftEar.addLine(to: CGPoint(x: 45, y: 28.5))
            leftEar.closeSubpath()
            layer.fill(leftEar, with: .color(fur))
            layer.stroke(leftEar, with: .color(outline), style: StrokeStyle(lineWidth: 2.0, lineJoin: .round))

            var leftInner = Path()
            leftInner.move(to: CGPoint(x: 35, y: 32.5))
            leftInner.addLine(to: CGPoint(x: 34.4, y: 23.2))
            leftInner.addLine(to: CGPoint(x: 41.8, y: 28.8))
            leftInner.closeSubpath()
            layer.fill(leftInner, with: .color(innerEar))

            var rightEar = Path()
            rightEar.move(to: CGPoint(x: 67.5, y: 36))
            rightEar.addLine(to: CGPoint(x: 68.5, y: 19))
            rightEar.addLine(to: CGPoint(x: 55, y: 28.5))
            rightEar.closeSubpath()
            layer.fill(rightEar, with: .color(fur))
            layer.stroke(rightEar, with: .color(outline), style: StrokeStyle(lineWidth: 2.0, lineJoin: .round))

            var rightInner = Path()
            rightInner.move(to: CGPoint(x: 65, y: 32.5))
            rightInner.addLine(to: CGPoint(x: 65.6, y: 23.2))
            rightInner.addLine(to: CGPoint(x: 58.2, y: 28.8))
            rightInner.closeSubpath()
            layer.fill(rightInner, with: .color(innerEar))

            // Head
            let head = Path(ellipseIn: CGRect(x: 30, y: 26, width: 40, height: 30))
            layer.fill(head, with: .color(fur))
            layer.stroke(head, with: .color(outline), lineWidth: 2.0)

            // Eyes
            let blink = isBlinking(time: time, animate: animate, period: 4.0)
            if isCelebrating {
                for ex in [42.0, 58.0] {
                    var happyEye = Path()
                    happyEye.move(to: CGPoint(x: ex - 4.0, y: 41.5))
                    happyEye.addQuadCurve(to: CGPoint(x: ex + 4.0, y: 41.5), control: CGPoint(x: ex, y: 36.0))
                    layer.stroke(happyEye, with: .color(eyeDark), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                }
            } else if blink || isPaused {
                for ex in [42.0, 58.0] {
                    var lid = Path()
                    lid.move(to: CGPoint(x: ex - 3.6, y: 40.5))
                    lid.addQuadCurve(to: CGPoint(x: ex + 3.6, y: 40.5), control: CGPoint(x: ex, y: isPaused ? 43.2 : 42.2))
                    layer.stroke(lid, with: .color(eyeDark), style: StrokeStyle(lineWidth: 2.1, lineCap: .round))
                }
            } else {
                for ex in [42.0, 58.0] {
                    let eye = Path(ellipseIn: CGRect(x: ex - 3.3, y: 37.2, width: 6.6, height: 6.8))
                    layer.fill(eye, with: .color(eyeDark))
                    let shine = Path(ellipseIn: CGRect(x: ex - 1.6, y: 38.4, width: 2.2, height: 2.2))
                    layer.fill(shine, with: .color(.white))
                }
            }

            // Nose & cute w-mouth
            var nose = Path()
            nose.move(to: CGPoint(x: 47.6, y: 44.5))
            nose.addLine(to: CGPoint(x: 52.4, y: 44.5))
            nose.addLine(to: CGPoint(x: 50, y: 47.3))
            nose.closeSubpath()
            layer.fill(nose, with: .color(noseColor))

            var mouth = Path()
            if isCelebrating {
                mouth.move(to: CGPoint(x: 46, y: 48.5))
                mouth.addQuadCurve(to: CGPoint(x: 54, y: 48.5), control: CGPoint(x: 50, y: 54.0))
                layer.fill(mouth, with: .color(noseColor.opacity(0.6)))
                layer.stroke(mouth, with: .color(outline), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            } else {
                mouth.move(to: CGPoint(x: 45.5, y: 48.4))
                mouth.addQuadCurve(to: CGPoint(x: 50, y: 47.3), control: CGPoint(x: 47.4, y: 50.8))
                mouth.addQuadCurve(to: CGPoint(x: 54.5, y: 48.4), control: CGPoint(x: 52.6, y: 50.8))
                layer.stroke(mouth, with: .color(outline), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            }

            // Whiskers
            var whiskers = Path()
            whiskers.move(to: CGPoint(x: 36, y: 43.5)); whiskers.addLine(to: CGPoint(x: 25, y: 42.0))
            whiskers.move(to: CGPoint(x: 36, y: 46.5)); whiskers.addLine(to: CGPoint(x: 25.5, y: 48.0))
            whiskers.move(to: CGPoint(x: 64, y: 43.5)); whiskers.addLine(to: CGPoint(x: 75, y: 42.0))
            whiskers.move(to: CGPoint(x: 64, y: 46.5)); whiskers.addLine(to: CGPoint(x: 74.5, y: 48.0))
            layer.stroke(whiskers, with: .color(outline.opacity(0.6)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))

            // Paws (raised joyfully when celebrating, resting on desk otherwise)
            if isCelebrating {
                let leftPaw = Path(ellipseIn: CGRect(x: 28, y: 54, width: 10, height: 11))
                let rightPaw = Path(ellipseIn: CGRect(x: 62, y: 54, width: 10, height: 11))
                layer.fill(leftPaw, with: .color(fur))
                layer.stroke(leftPaw, with: .color(outline), lineWidth: 1.8)
                layer.fill(rightPaw, with: .color(fur))
                layer.stroke(rightPaw, with: .color(outline), lineWidth: 1.8)
            }
        }

        // Desk + live focus gauge bar
        if !isCelebrating {
            let desk = Path(roundedRect: CGRect(x: 16, y: 74.5, width: 68, height: 6.5), cornerRadius: 3.2)
            context.fill(desk, with: .color(deskColor))
            context.stroke(desk, with: .color(outline.opacity(0.65)), lineWidth: 1.2)

            if let p = focusProgress {
                let barTrack = Path(roundedRect: CGRect(x: 28, y: 76.5, width: 44, height: 2.5), cornerRadius: 1.25)
                context.fill(barTrack, with: .color(.white.opacity(0.35)))
                if p > 0.01 {
                    let barFill = Path(roundedRect: CGRect(x: 28, y: 76.5, width: 44 * CGFloat(p), height: 2.5), cornerRadius: 1.25)
                    context.fill(barFill, with: .color(accentColor))
                }
            }

            // Tiny neat paws tucked onto desk edge
            for px in [36.0, 54.0] {
                let paw = Path(roundedRect: CGRect(x: px, y: 71.2, width: 10, height: 6.2), cornerRadius: 3.1)
                context.fill(paw, with: .color(fur))
                context.stroke(paw, with: .color(outline), lineWidth: 1.5)
            }
        } else {
            drawSparkleBurst(in: &context, time: time, animate: animate)
        }
    }

    // MARK: - Sprout Mascot

    private func drawSprout(in context: inout GraphicsContext, time: Double, animate: Bool) {
        let potBody = Color(red: 0.82, green: 0.48, blue: 0.35)
        let potRim = Color(red: 0.72, green: 0.39, blue: 0.27)
        let potStroke = Color(red: 0.49, green: 0.25, blue: 0.17)
        let soilColor = Color(red: 0.36, green: 0.24, blue: 0.19)
        let stemColor = Color(red: 0.31, green: 0.64, blue: 0.39)
        let leafColor = Color(red: 0.38, green: 0.72, blue: 0.44)
        let goldCenter = Color(red: 0.96, green: 0.78, blue: 0.28)
        let faceDark = Color(red: 0.27, green: 0.15, blue: 0.11)

        let growthProgress: Double
        let ringProgress: Double?
        switch state {
        case .idle:
            growthProgress = 0.0
            ringProgress = nil
        case .focusing(let p), .paused(let p):
            growthProgress = MascotState.clampedProgress(p)
            ringProgress = growthProgress
        case .resting:
            growthProgress = 0.58
            ringProgress = nil
        case .celebrating:
            growthProgress = 1.0
            ringProgress = nil
        }

        let isResting: Bool = {
            if case .resting = state { return true }
            return false
        }()
        let isCelebrating = state == .celebrating

        drawBackdropHalo(
            in: &context,
            progress: ringProgress,
            time: time,
            animate: animate,
            isCelebrating: isCelebrating
        )

        // Soft ground shadow
        let shadow = Path(ellipseIn: CGRect(x: 32, y: 82.5, width: 36, height: 5.5))
        context.fill(shadow, with: .color(Color.primary.opacity(0.10)))

        let breezeAngle: Double = isResting ? (animate ? sin(time * 1.5) * 5.0 : 2.5) : (state == .celebrating && animate ? sin(time * 4.5) * 3.5 : (animate ? sin(time * 1.8) * 1.8 : 0))
        let celebrationLift: CGFloat = isCelebrating ? (animate ? CGFloat(-abs(sin(time * 4.8)) * 3.0) : 0) : 0

        context.drawLayer { layer in
            layer.translateBy(x: 0, y: celebrationLift)

            // Growing plant rooted at (50, 62)
            layer.drawLayer { plantLayer in
                plantLayer.translateBy(x: 50, y: 61)
                plantLayer.rotate(by: .degrees(breezeAngle))

                if growthProgress < 0.08 {
                    // Cozy seed tucked in the soil mound
                    let seed = Path(ellipseIn: CGRect(x: -5.5, y: -6.2, width: 11, height: 8.6))
                    plantLayer.fill(seed, with: .color(Color(red: 0.78, green: 0.62, blue: 0.42)))
                    plantLayer.stroke(seed, with: .color(potStroke), lineWidth: 1.6)

                    var seam = Path()
                    seam.move(to: CGPoint(x: 0, y: -5.5))
                    seam.addQuadCurve(to: CGPoint(x: 1.5, y: -0.5), control: CGPoint(x: -2.0, y: -2.6))
                    plantLayer.stroke(seam, with: .color(potStroke.opacity(0.7)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
                } else {
                    // Stem emerges smoothly from 0.05 -> 1.0
                    let stemFactor = min(max((growthProgress - 0.05) / 0.60, 0.12), 1.0)
                    let stemHeight = CGFloat(6.0 + 24.5 * stemFactor)
                    let curveOffset = CGFloat(sin(growthProgress * Double.pi) * 2.5)

                    var stem = Path()
                    stem.move(to: CGPoint(x: 0, y: 0))
                    stem.addQuadCurve(
                        to: CGPoint(x: 0, y: -stemHeight),
                        control: CGPoint(x: -curveOffset, y: -stemHeight * 0.55)
                    )
                    plantLayer.stroke(
                        stem,
                        with: .color(stemColor),
                        style: StrokeStyle(lineWidth: 3.6, lineCap: .round)
                    )

                    // Twin leaves unfurl between 0.22 -> 0.62
                    if growthProgress > 0.20 {
                        let leafFactor = min(max((growthProgress - 0.20) / 0.36, 0.0), 1.0)
                        let leafScale = CGFloat(0.25 + 0.75 * leafFactor)
                        let attachY = -stemHeight * 0.56

                        drawLeaf(
                            in: &plantLayer,
                            origin: CGPoint(x: -1.0, y: attachY),
                            side: -1,
                            scale: leafScale,
                            angleDegrees: -32 + (1 - leafFactor) * 25,
                            color: leafColor,
                            veinColor: stemColor
                        )
                        drawLeaf(
                            in: &plantLayer,
                            origin: CGPoint(x: 1.0, y: attachY - 2.2),
                            side: 1,
                            scale: leafScale * 0.96,
                            angleDegrees: 30 - (1 - leafFactor) * 25,
                            color: leafColor,
                            veinColor: stemColor
                        )
                    }

                    // Flower bud (0.55 -> 0.80) opening into full bloom (0.75 -> 1.0)
                    let tip = CGPoint(x: 0, y: -stemHeight)
                    if growthProgress >= 0.52 && growthProgress < 0.78 {
                        let budFactor = min(max((growthProgress - 0.52) / 0.26, 0.0), 1.0)
                        let budW = CGFloat(6.0 + 7.2 * budFactor)
                        let budH = CGFloat(7.8 + 7.0 * budFactor)
                        let bud = Path(ellipseIn: CGRect(x: tip.x - budW * 0.5, y: tip.y - budH + 2.5, width: budW, height: budH))
                        plantLayer.fill(bud, with: .color(accentColor))
                        plantLayer.stroke(bud, with: .color(potStroke.opacity(0.35)), lineWidth: 1.1)

                        // Tiny sepal hugs under bud
                        var sepal = Path()
                        sepal.move(to: CGPoint(x: tip.x - budW * 0.42, y: tip.y + 1))
                        sepal.addQuadCurve(to: CGPoint(x: tip.x, y: tip.y + 3.5), control: CGPoint(x: tip.x - 2, y: tip.y + 3.5))
                        sepal.addQuadCurve(to: CGPoint(x: tip.x + budW * 0.42, y: tip.y + 1), control: CGPoint(x: tip.x + 2, y: tip.y + 3.5))
                        plantLayer.stroke(sepal, with: .color(stemColor), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
                    } else if growthProgress >= 0.78 {
                        let bloomFactor = min(max((growthProgress - 0.78) / 0.22, 0.0), 1.0)
                        let petalCount = 5
                        let petalDist = CGFloat(4.2 + 4.0 * bloomFactor)
                        let petalR = CGFloat(4.4 + 2.0 * bloomFactor)
                        let flowerCenter = CGPoint(x: tip.x, y: tip.y - 3.0)

                        for index in 0..<petalCount {
                            let angle = Double(index) * (2.0 * Double.pi / Double(petalCount)) - Double.pi * 0.5
                            let px = flowerCenter.x + CGFloat(cos(angle)) * petalDist
                            let py = flowerCenter.y + CGFloat(sin(angle)) * petalDist
                            let petal = Path(ellipseIn: CGRect(
                                x: px - petalR,
                                y: py - petalR,
                                width: petalR * 2,
                                height: petalR * 2
                            ))
                            plantLayer.fill(petal, with: .color(accentColor))
                            plantLayer.stroke(petal, with: .color(.white.opacity(0.28)), lineWidth: 0.9)
                        }

                        let centerR = CGFloat(4.0 + 1.2 * bloomFactor)
                        let disc = Path(ellipseIn: CGRect(
                            x: flowerCenter.x - centerR,
                            y: flowerCenter.y - centerR,
                            width: centerR * 2,
                            height: centerR * 2
                        ))
                        plantLayer.fill(disc, with: .color(goldCenter))
                        plantLayer.stroke(disc, with: .color(potStroke.opacity(0.25)), lineWidth: 1.0)
                    }
                }
            }

            // Soil mound peeking above rim
            let soil = Path(ellipseIn: CGRect(x: 34.5, y: 56.5, width: 31, height: 8.5))
            layer.fill(soil, with: .color(soilColor))

            // Terracotta pot body
            var pot = Path()
            pot.move(to: CGPoint(x: 33.5, y: 63))
            pot.addLine(to: CGPoint(x: 37.5, y: 82.5))
            pot.addQuadCurve(to: CGPoint(x: 41.5, y: 84.5), control: CGPoint(x: 38.0, y: 84.5))
            pot.addLine(to: CGPoint(x: 58.5, y: 84.5))
            pot.addQuadCurve(to: CGPoint(x: 62.5, y: 82.5), control: CGPoint(x: 62.0, y: 84.5))
            pot.addLine(to: CGPoint(x: 66.5, y: 63))
            pot.closeSubpath()
            layer.fill(pot, with: .color(potBody))
            layer.stroke(pot, with: .color(potStroke), style: StrokeStyle(lineWidth: 1.8, lineJoin: .round))

            // Subtle highlight stripe on pot left edge
            var highlight = Path()
            highlight.move(to: CGPoint(x: 38.5, y: 67.5))
            highlight.addLine(to: CGPoint(x: 40.8, y: 80.5))
            layer.stroke(highlight, with: .color(.white.opacity(0.24)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

            // Pot rim lip
            let rim = Path(roundedRect: CGRect(x: 30.5, y: 58.5, width: 39, height: 6.5), cornerRadius: 3.2)
            layer.fill(rim, with: .color(potRim))
            layer.stroke(rim, with: .color(potStroke), lineWidth: 1.7)

            // Cute understated face on pot
            if isCelebrating {
                for ex in [44.5, 55.5] {
                    var eye = Path()
                    eye.move(to: CGPoint(x: ex - 2.3, y: 73.2))
                    eye.addQuadCurve(to: CGPoint(x: ex + 2.3, y: 73.2), control: CGPoint(x: ex, y: 69.8))
                    layer.stroke(eye, with: .color(faceDark), style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
                }
            } else if isResting {
                for ex in [44.5, 55.5] {
                    var eye = Path()
                    eye.move(to: CGPoint(x: ex - 2.2, y: 72.5))
                    eye.addQuadCurve(to: CGPoint(x: ex + 2.2, y: 72.5), control: CGPoint(x: ex, y: 74.8))
                    layer.stroke(eye, with: .color(faceDark), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                }
            } else {
                for ex in [44.5, 55.5] {
                    let eye = Path(ellipseIn: CGRect(x: ex - 1.6, y: 71.2, width: 3.2, height: 3.2))
                    layer.fill(eye, with: .color(faceDark))
                }
            }

            var smile = Path()
            smile.move(to: CGPoint(x: 47.2, y: 76.4))
            smile.addQuadCurve(to: CGPoint(x: 52.8, y: 76.4), control: CGPoint(x: 50, y: isCelebrating ? 80.0 : 78.6))
            layer.stroke(smile, with: .color(faceDark), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        }

        if isResting {
            // Gentle minimalist breeze curls
            let drift: Double = animate ? (time * 12.0).truncatingRemainder(dividingBy: 14.0) : 0.0
            for (yPos, offset) in [(28.0, 0.0), (39.0, 7.0)] {
                var gust = Path()
                let xShift: Double = animate ? (drift + offset).truncatingRemainder(dividingBy: 14.0) : 6.0
                let xBase = CGFloat(14.0 + xShift)
                let y = CGFloat(yPos)
                gust.move(to: CGPoint(x: xBase, y: y))
                gust.addQuadCurve(to: CGPoint(x: xBase + 13, y: y), control: CGPoint(x: xBase + 6.5, y: y - 3.5))
                context.stroke(
                    gust,
                    with: .color(accentColor.opacity(0.55)),
                    style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
                )
            }
        } else if isCelebrating {
            drawSparkleBurst(in: &context, time: time, animate: animate)
        }
    }

    private func drawLeaf(
        in context: inout GraphicsContext,
        origin: CGPoint,
        side: CGFloat,
        scale: CGFloat,
        angleDegrees: Double,
        color: Color,
        veinColor: Color
    ) {
        context.drawLayer { leafLayer in
            leafLayer.translateBy(x: origin.x, y: origin.y)
            leafLayer.rotate(by: .degrees(angleDegrees))
            leafLayer.scaleBy(x: scale, y: scale)

            var leaf = Path()
            leaf.move(to: .zero)
            leaf.addCurve(
                to: CGPoint(x: side * 20, y: -6),
                control1: CGPoint(x: side * 6, y: -11),
                control2: CGPoint(x: side * 15, y: -11)
            )
            leaf.addCurve(
                to: .zero,
                control1: CGPoint(x: side * 15, y: 2.5),
                control2: CGPoint(x: side * 6, y: 3.5)
            )
            leaf.closeSubpath()
            leafLayer.fill(leaf, with: .color(color))
            leafLayer.stroke(leaf, with: .color(veinColor.opacity(0.55)), lineWidth: 1.2)

            var vein = Path()
            vein.move(to: CGPoint(x: side * 2, y: -0.5))
            vein.addQuadCurve(to: CGPoint(x: side * 15, y: -5.2), control: CGPoint(x: side * 8.5, y: -3.2))
            leafLayer.stroke(vein, with: .color(veinColor.opacity(0.65)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
        }
    }

    // MARK: - Owl Mascot

    private func drawOwl(in context: inout GraphicsContext, time: Double, animate: Bool) {
        let plumage = Color(red: 0.50, green: 0.44, blue: 0.43)
        let wingColor = Color(red: 0.40, green: 0.35, blue: 0.34)
        let bellyCream = Color(red: 0.95, green: 0.91, blue: 0.85)
        let outline = Color(red: 0.25, green: 0.21, blue: 0.20)
        let beakGold = Color(red: 0.92, green: 0.67, blue: 0.22)
        let perchBrown = Color(red: 0.56, green: 0.39, blue: 0.26)
        let eyeDark = Color(red: 0.14, green: 0.12, blue: 0.14)

        let ringProgress: Double?
        switch state {
        case .focusing(let p), .paused(let p):
            ringProgress = p
        case .idle, .resting, .celebrating:
            ringProgress = nil
        }

        let isResting: Bool = {
            if case .resting = state { return true }
            return false
        }()
        let isPaused: Bool = {
            if case .paused = state { return true }
            return false
        }()
        let isCelebrating = state == .celebrating

        drawBackdropHalo(
            in: &context,
            progress: ringProgress,
            time: time,
            animate: animate,
            isCelebrating: isCelebrating
        )

        // Branch perch + small leaf accent
        let branch = Path(roundedRect: CGRect(x: 17, y: 73, width: 66, height: 6.2), cornerRadius: 3.1)
        context.fill(branch, with: .color(perchBrown))
        context.stroke(branch, with: .color(outline.opacity(0.65)), lineWidth: 1.2)
        drawLeaf(
            in: &context,
            origin: CGPoint(x: 78, y: 75.5),
            side: 1,
            scale: 0.48,
            angleDegrees: -18,
            color: Color(red: 0.39, green: 0.70, blue: 0.45),
            veinColor: Color(red: 0.26, green: 0.50, blue: 0.31)
        )

        let hopY: CGFloat = isCelebrating ? (animate ? CGFloat(-abs(sin(time * 5.2)) * 6.5) : -3.0) : 0
        let breathScale: CGFloat = isResting ? (animate ? CGFloat(1.0 + 0.032 * sin(time * 1.4)) : 1.0) : (animate ? CGFloat(1.0 + 0.015 * sin(time * 2.1)) : 1.0)
        let wingFlapDeg: Double = isCelebrating ? (animate ? -38.0 - sin(time * 11.0) * 20.0 : -44.0) : 0.0
        let headTiltDeg: Double = (state == .idle || isPaused || isResting) ? 0.0 : (animate ? sin(time * 1.2) * 2.4 : 0.0)
        let blink = isBlinking(time: time, animate: animate, period: 3.5)

        context.drawLayer { layer in
            layer.translateBy(x: 50, y: 73 + hopY)
            layer.scaleBy(x: 1.0, y: breathScale)
            layer.translateBy(x: -50, y: -73)

            // Left wing
            layer.drawLayer { wLayer in
                wLayer.translateBy(x: 31, y: 46)
                wLayer.rotate(by: .degrees(-wingFlapDeg))
                let lWing = Path(ellipseIn: CGRect(x: -7, y: -3, width: 12.5, height: 27))
                wLayer.fill(lWing, with: .color(wingColor))
                wLayer.stroke(lWing, with: .color(outline), lineWidth: 1.7)
            }

            // Right wing
            layer.drawLayer { wLayer in
                wLayer.translateBy(x: 69, y: 46)
                wLayer.rotate(by: .degrees(wingFlapDeg))
                let rWing = Path(ellipseIn: CGRect(x: -5.5, y: -3, width: 12.5, height: 27))
                wLayer.fill(rWing, with: .color(wingColor))
                wLayer.stroke(rWing, with: .color(outline), lineWidth: 1.7)
            }

            // Plump owl torso (slightly tucked low when resting)
            let bodyTop: CGFloat = isResting ? 28.0 : 23.0
            let bodyHeight: CGFloat = 74.0 - bodyTop
            let body = Path(ellipseIn: CGRect(x: 29, y: bodyTop, width: 42, height: bodyHeight))
            layer.fill(body, with: .color(plumage))
            layer.stroke(body, with: .color(outline), lineWidth: 2.0)

            // Accent scarf collar on chest
            var scarf = Path()
            scarf.move(to: CGPoint(x: 33, y: bodyTop + 26.5))
            scarf.addQuadCurve(to: CGPoint(x: 67, y: bodyTop + 26.5), control: CGPoint(x: 50, y: bodyTop + 31.5))
            layer.stroke(scarf, with: .color(accentColor), style: StrokeStyle(lineWidth: 3.8, lineCap: .round))

            // Cream belly oval + soft feather chevrons
            let belly = Path(ellipseIn: CGRect(x: 37.5, y: bodyTop + 27.5, width: 25, height: bodyHeight - 30.5))
            layer.fill(belly, with: .color(bellyCream))

            var feathers = Path()
            for row in 0..<2 {
                let fy = bodyTop + 33.5 + CGFloat(row) * 5.8
                for fx: CGFloat in [45.5, 54.5] {
                    feathers.move(to: CGPoint(x: fx - 2.2, y: fy))
                    feathers.addQuadCurve(to: CGPoint(x: fx + 2.2, y: fy), control: CGPoint(x: fx, y: fy + 2.6))
                }
            }
            layer.stroke(feathers, with: .color(plumage.opacity(0.45)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))

            // Subtle ear tufts
            var lTuft = Path()
            lTuft.move(to: CGPoint(x: 34, y: bodyTop + 9))
            lTuft.addLine(to: CGPoint(x: 31, y: bodyTop - 4))
            lTuft.addLine(to: CGPoint(x: 42, y: bodyTop + 3))
            lTuft.closeSubpath()
            layer.fill(lTuft, with: .color(plumage))
            layer.stroke(lTuft, with: .color(outline), style: StrokeStyle(lineWidth: 1.8, lineJoin: .round))

            var rTuft = Path()
            rTuft.move(to: CGPoint(x: 66, y: bodyTop + 9))
            rTuft.addLine(to: CGPoint(x: 69, y: bodyTop - 4))
            rTuft.addLine(to: CGPoint(x: 58, y: bodyTop + 3))
            rTuft.closeSubpath()
            layer.fill(rTuft, with: .color(plumage))
            layer.stroke(rTuft, with: .color(outline), style: StrokeStyle(lineWidth: 1.8, lineJoin: .round))

            // Head facial disc with subtle tilt
            layer.drawLayer { headLayer in
                headLayer.translateBy(x: 50, y: bodyTop + 16)
                headLayer.rotate(by: .degrees(headTiltDeg))

                let lDisc = Path(ellipseIn: CGRect(x: -17, y: -9.5, width: 19, height: 19))
                let rDisc = Path(ellipseIn: CGRect(x: -2, y: -9.5, width: 19, height: 19))
                headLayer.fill(lDisc, with: .color(bellyCream))
                headLayer.fill(rDisc, with: .color(bellyCream))

                if isCelebrating {
                    for ex in [-8.0, 8.0] {
                        var eye = Path()
                        eye.move(to: CGPoint(x: ex - 4.4, y: 1.0))
                        eye.addQuadCurve(to: CGPoint(x: ex + 4.4, y: 1.0), control: CGPoint(x: ex, y: -5.2))
                        headLayer.stroke(eye, with: .color(eyeDark), style: StrokeStyle(lineWidth: 2.3, lineCap: .round))
                    }
                } else if isResting || blink || isPaused {
                    for ex in [-8.0, 8.0] {
                        var eye = Path()
                        eye.move(to: CGPoint(x: ex - 4.2, y: 0.0))
                        eye.addQuadCurve(to: CGPoint(x: ex + 4.2, y: 0.0), control: CGPoint(x: ex, y: 3.8))
                        headLayer.stroke(eye, with: .color(eyeDark), style: StrokeStyle(lineWidth: 2.1, lineCap: .round))
                    }
                } else {
                    for ex in [-8.0, 8.0] {
                        let pupil = Path(ellipseIn: CGRect(x: ex - 4.2, y: -4.2, width: 8.4, height: 8.4))
                        headLayer.fill(pupil, with: .color(eyeDark))
                        let catchlight = Path(ellipseIn: CGRect(x: ex - 1.9, y: -2.4, width: 2.7, height: 2.7))
                        headLayer.fill(catchlight, with: .color(.white))
                    }
                }

                // Golden triangular beak
                var beak = Path()
                beak.move(to: CGPoint(x: -3.2, y: 3.0))
                beak.addLine(to: CGPoint(x: 3.2, y: 3.0))
                beak.addLine(to: CGPoint(x: 0, y: 9.2))
                beak.closeSubpath()
                headLayer.fill(beak, with: .color(beakGold))
                headLayer.stroke(beak, with: .color(outline), style: StrokeStyle(lineWidth: 1.3, lineJoin: .round))
            }

            // Little perched talons
            for tx: CGFloat in [40.5, 54.7] {
                for toe in 0..<2 {
                    let foot = Path(ellipseIn: CGRect(x: tx + CGFloat(toe) * 3.8 - 1.5, y: 71.2, width: 4.0, height: 5.0))
                    layer.fill(foot, with: .color(beakGold))
                    layer.stroke(foot, with: .color(outline), lineWidth: 1.0)
                }
            }
        }

        if isResting {
            drawFloatingZzz(in: &context, start: CGPoint(x: 64, y: 29), time: time, animate: animate)
        } else if isCelebrating {
            drawSparkleBurst(in: &context, time: time, animate: animate)
        }
    }

    // MARK: - Tomato Mascot

    private func tomatoBodyPath() -> Path {
        var body = Path()
        body.move(to: CGPoint(x: 50, y: 29.5))
        body.addCurve(to: CGPoint(x: 80.5, y: 55.5), control1: CGPoint(x: 68, y: 24), control2: CGPoint(x: 80.5, y: 36.5))
        body.addCurve(to: CGPoint(x: 50, y: 80.5), control1: CGPoint(x: 80.5, y: 72.5), control2: CGPoint(x: 67.5, y: 80.5))
        body.addCurve(to: CGPoint(x: 19.5, y: 55.5), control1: CGPoint(x: 32.5, y: 80.5), control2: CGPoint(x: 19.5, y: 72.5))
        body.addCurve(to: CGPoint(x: 50, y: 29.5), control1: CGPoint(x: 19.5, y: 36.5), control2: CGPoint(x: 32, y: 24))
        body.closeSubpath()
        return body
    }

    private func drawTomato(in context: inout GraphicsContext, time: Double, animate: Bool) {
        let calyxGreen = Color(red: 0.31, green: 0.62, blue: 0.36)
        let calyxStroke = Color(red: 0.18, green: 0.38, blue: 0.22)
        let faceDark = Color(red: 0.22, green: 0.13, blue: 0.13)
        let cheekRose = Color(red: 0.96, green: 0.56, blue: 0.58)
        let lensDark = Color(red: 0.13, green: 0.15, blue: 0.19)

        let fillLevel: Double
        let ringProgress: Double?
        switch state {
        case .idle:
            fillLevel = 0.32
            ringProgress = nil
        case .focusing(let p), .paused(let p):
            fillLevel = MascotState.clampedProgress(p)
            ringProgress = fillLevel
        case .resting, .celebrating:
            fillLevel = 1.0
            ringProgress = nil
        }

        let isResting: Bool = {
            if case .resting = state { return true }
            return false
        }()
        let isPaused: Bool = {
            if case .paused = state { return true }
            return false
        }()
        let isCelebrating = state == .celebrating
        let isFocusing: Bool = {
            if case .focusing = state { return true }
            return false
        }()

        drawBackdropHalo(
            in: &context,
            progress: ringProgress,
            time: time,
            animate: animate,
            isCelebrating: isCelebrating
        )

        // Ground shadow
        let shadow = Path(ellipseIn: CGRect(x: 31, y: 80.5, width: 38, height: 5.5))
        context.fill(shadow, with: .color(Color.primary.opacity(0.11)))

        let hopY: CGFloat = isCelebrating ? (animate ? CGFloat(-abs(sin(time * 5.2)) * 7.5) : -3.5) : 0
        let swayDeg: Double = isResting ? (animate ? sin(time * 1.4) * 3.0 : 2.0) : (isCelebrating && animate ? sin(time * 4.6) * 4.0 : 0.0)
        let breathScale: CGFloat = isFocusing && animate ? CGFloat(1.0 + 0.018 * sin(time * 2.2)) : 1.0

        context.drawLayer { layer in
            layer.translateBy(x: 50, y: 55 + hopY)
            layer.rotate(by: .degrees(swayDeg))
            layer.scaleBy(x: breathScale, y: 2.0 - breathScale)
            layer.translateBy(x: -50, y: -55)

            let body = tomatoBodyPath()

            // Unripe base shell
            layer.fill(body, with: .color(accentColor.opacity(0.18)))

            // Ripening level fill clipped strictly to tomato silhouette
            if fillLevel > 0.002 {
                layer.drawLayer { fillLayer in
                    fillLayer.clip(to: body)
                    let topY = CGFloat(81.0 - 54.5 * fillLevel)
                    let waveAmp: CGFloat = (isFocusing && animate && fillLevel < 0.99) ? 2.2 : 0.0
                    let wavePhase = animate ? time * 3.0 : 0.0

                    var liquid = Path()
                    liquid.move(to: CGPoint(x: 16, y: 84))
                    liquid.addLine(to: CGPoint(x: 16, y: topY))
                    let steps = 16
                    for i in 0...steps {
                        let t = Double(i) / Double(steps)
                        let lx = CGFloat(16.0 + t * 68.0)
                        let ly = topY + CGFloat(sin(t * Double.pi * 2.2 + wavePhase)) * waveAmp
                        liquid.addLine(to: CGPoint(x: lx, y: ly))
                    }
                    liquid.addLine(to: CGPoint(x: 84, y: 84))
                    liquid.closeSubpath()

                    let fillOpacity = 0.55 + 0.45 * fillLevel
                    let topColor = accentColor.opacity(fillOpacity * 0.92)
                    let bottomColor = accentColor.opacity(fillOpacity)
                    fillLayer.fill(
                        liquid,
                        with: .linearGradient(
                            Gradient(colors: [topColor, bottomColor]),
                            startPoint: CGPoint(x: 50, y: topY),
                            endPoint: CGPoint(x: 50, y: 81)
                        )
                    )
                }
            }

            // Crisp outer rim
            layer.stroke(body, with: .color(accentColor.opacity(0.85)), lineWidth: 2.1)

            // Glossy upper-left highlight
            var gloss = Path()
            gloss.move(to: CGPoint(x: 28, y: 49))
            gloss.addQuadCurve(to: CGPoint(x: 37, y: 36), control: CGPoint(x: 28.5, y: 39.5))
            layer.stroke(gloss, with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))

            // Leafy green calyx cap + stem
            var calyx = Path()
            calyx.move(to: CGPoint(x: 50, y: 27.5))
            calyx.addLine(to: CGPoint(x: 34, y: 23.5))
            calyx.addQuadCurve(to: CGPoint(x: 42, y: 32), control: CGPoint(x: 36, y: 30))
            calyx.addQuadCurve(to: CGPoint(x: 50, y: 36.5), control: CGPoint(x: 46, y: 36.5))
            calyx.addQuadCurve(to: CGPoint(x: 58, y: 32), control: CGPoint(x: 54, y: 36.5))
            calyx.addQuadCurve(to: CGPoint(x: 66, y: 23.5), control: CGPoint(x: 64, y: 30))
            calyx.closeSubpath()
            layer.fill(calyx, with: .color(calyxGreen))
            layer.stroke(calyx, with: .color(calyxStroke), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))

            var stem = Path()
            stem.move(to: CGPoint(x: 50, y: 27.5))
            stem.addQuadCurve(to: CGPoint(x: 56, y: 15.5), control: CGPoint(x: 49.5, y: 19))
            layer.stroke(stem, with: .color(calyxStroke), style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
            layer.stroke(stem, with: .color(calyxGreen), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))

            // Expression
            if isResting {
                // Cool sunglasses for break mode
                let leftLens = Path(roundedRect: CGRect(x: 31.5, y: 47.5, width: 15.5, height: 10.5), cornerRadius: 4.5)
                let rightLens = Path(roundedRect: CGRect(x: 53, y: 47.5, width: 15.5, height: 10.5), cornerRadius: 4.5)
                layer.fill(leftLens, with: .color(lensDark))
                layer.fill(rightLens, with: .color(lensDark))

                var bridge = Path()
                bridge.move(to: CGPoint(x: 47, y: 50.5))
                bridge.addLine(to: CGPoint(x: 53, y: 50.5))
                bridge.move(to: CGPoint(x: 24.5, y: 49.5))
                bridge.addLine(to: CGPoint(x: 31.5, y: 50.5))
                bridge.move(to: CGPoint(x: 68.5, y: 50.5))
                bridge.addLine(to: CGPoint(x: 75.5, y: 49.5))
                layer.stroke(bridge, with: .color(lensDark), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))

                // Crisp angled lens glare lines
                var glare = Path()
                glare.move(to: CGPoint(x: 35, y: 55.2)); glare.addLine(to: CGPoint(x: 39.2, y: 49.5))
                glare.move(to: CGPoint(x: 56.5, y: 55.2)); glare.addLine(to: CGPoint(x: 60.7, y: 49.5))
                layer.stroke(glare, with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1.7, lineCap: .round))

                var chillSmile = Path()
                chillSmile.move(to: CGPoint(x: 45, y: 65.5))
                chillSmile.addQuadCurve(to: CGPoint(x: 55.5, y: 64), control: CGPoint(x: 51, y: 69))
                layer.stroke(chillSmile, with: .color(faceDark), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
            } else {
                // Evolving cheerful eyes & smile based on progress
                let cheekOpacity = fillLevel > 0.68 || isCelebrating ? 0.45 : 0.22
                for cx in [33.5, 66.5] {
                    let cheek = Path(ellipseIn: CGRect(x: cx - 4.2, y: 57.8, width: 8.4, height: 5.0))
                    layer.fill(cheek, with: .color(cheekRose.opacity(cheekOpacity)))
                }

                if isCelebrating {
                    for ex in [41.0, 59.0] {
                        var eye = Path()
                        eye.move(to: CGPoint(x: ex - 4.2, y: 54))
                        eye.addQuadCurve(to: CGPoint(x: ex + 4.2, y: 54), control: CGPoint(x: ex, y: 48.0))
                        layer.stroke(eye, with: .color(faceDark), style: StrokeStyle(lineWidth: 2.3, lineCap: .round))
                    }
                    var laugh = Path()
                    laugh.move(to: CGPoint(x: 43, y: 61))
                    laugh.addQuadCurve(to: CGPoint(x: 57, y: 61), control: CGPoint(x: 50, y: 73))
                    laugh.closeSubpath()
                    layer.fill(laugh, with: .color(faceDark))
                } else if isPaused {
                    for ex in [41.0, 59.0] {
                        var eye = Path()
                        eye.move(to: CGPoint(x: ex - 3.6, y: 53.5))
                        eye.addLine(to: CGPoint(x: ex + 3.6, y: 53.5))
                        layer.stroke(eye, with: .color(faceDark), style: StrokeStyle(lineWidth: 2.1, lineCap: .round))
                    }
                    var calmMouth = Path()
                    calmMouth.move(to: CGPoint(x: 45.5, y: 63.5))
                    calmMouth.addQuadCurve(to: CGPoint(x: 54.5, y: 63.5), control: CGPoint(x: 50, y: 65.8))
                    layer.stroke(calmMouth, with: .color(faceDark), style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
                } else {
                    let eyeRadius: CGFloat = fillLevel >= 0.30 ? 3.5 : 2.8
                    for ex: CGFloat in [41.0, 59.0] {
                        let eye = Path(ellipseIn: CGRect(x: ex - eyeRadius, y: 53 - eyeRadius, width: eyeRadius * 2, height: eyeRadius * 2))
                        layer.fill(eye, with: .color(faceDark))
                        if fillLevel >= 0.30 {
                            let glint = Path(ellipseIn: CGRect(x: ex - 1.6, y: 53 - eyeRadius + 1.0, width: 2.2, height: 2.2))
                            layer.fill(glint, with: .color(.white))
                        }
                    }

                    var smile = Path()
                    if fillLevel >= 0.75 {
                        smile.move(to: CGPoint(x: 43, y: 61.5))
                        smile.addQuadCurve(to: CGPoint(x: 57, y: 61.5), control: CGPoint(x: 50, y: 71.5))
                        smile.closeSubpath()
                        layer.fill(smile, with: .color(faceDark))
                    } else if fillLevel >= 0.30 {
                        smile.move(to: CGPoint(x: 44, y: 62.5))
                        smile.addQuadCurve(to: CGPoint(x: 56, y: 62.5), control: CGPoint(x: 50, y: 69.0))
                        layer.stroke(smile, with: .color(faceDark), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
                    } else {
                        smile.move(to: CGPoint(x: 45.5, y: 63.0))
                        smile.addQuadCurve(to: CGPoint(x: 54.5, y: 63.0), control: CGPoint(x: 50, y: 66.5))
                        layer.stroke(smile, with: .color(faceDark), style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
                    }
                }
            }
        }

        if isCelebrating {
            drawConfettiBurst(in: &context, time: time, animate: animate)
        }
    }

    private func drawConfettiBurst(
        in context: inout GraphicsContext,
        time: Double,
        animate: Bool
    ) {
        let gold = Color(red: 0.96, green: 0.76, blue: 0.28)
        let sage = Theme.sage
        let indigo = Theme.indigo

        let pieces: [(CGFloat, CGFloat, Double, Color, Double)] = [
            (18, 22, -28, accentColor, 0.0),
            (31, 14, 22, gold, 0.8),
            (69, 14, -20, sage, 1.5),
            (82, 24, 34, indigo, 2.2),
            (14, 42, 40, gold, 2.9),
            (86, 40, -35, accentColor, 3.6),
            (22, 62, -18, sage, 4.1),
            (79, 60, 26, gold, 4.8)
        ]

        for (bx, by, rotDeg, color, phase) in pieces {
            let driftY: CGFloat = animate ? CGFloat(sin(time * 3.4 + phase) * 3.6) : 0
            let driftRot: Double = animate ? rotDeg + sin(time * 2.8 + phase) * 24.0 : rotDeg

            context.drawLayer { pLayer in
                pLayer.translateBy(x: bx, y: by + driftY)
                pLayer.rotate(by: .degrees(driftRot))
                let rect = Path(roundedRect: CGRect(x: -3.2, y: -1.5, width: 6.4, height: 3.0), cornerRadius: 1.0)
                pLayer.fill(rect, with: .color(color.opacity(0.92)))
            }
        }
    }
}
