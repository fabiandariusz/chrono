import AppKit
import ChronoCore
import SwiftUI

@MainActor
final class FloatingWidgetController: NSObject, NSWindowDelegate {
    static let panelSize = CGSize(width: 148, height: 148)
    private static let defaultInset: CGFloat = 24

    private let appState: AppState
    private var panel: NSPanel?
    private(set) var isVisible: Bool = false
    private var onOriginChange: ((CodablePoint) -> Void)?
    private var isPositioningProgrammatically = false
    private var lastReportedOrigin: CGPoint?

    init(appState: AppState, onOriginChange: ((CodablePoint) -> Void)? = nil) {
        self.appState = appState
        self.onOriginChange = onOriginChange
        super.init()
    }

    func show(savedOrigin: CodablePoint?) {
        let panel = ensurePanel()
        let visibleFrames = NSScreen.screens.map(\.visibleFrame)
        let fallbackFrame = NSScreen.main?.visibleFrame ?? NSScreen.screens.first?.visibleFrame

        let targetOrigin: CGPoint
        if let savedOrigin {
            let requested = CGPoint(x: savedOrigin.x, y: savedOrigin.y)
            targetOrigin = Self.clampedOrigin(
                requested,
                size: Self.panelSize,
                visibleFrames: visibleFrames,
                fallbackScreenFrame: fallbackFrame
            )
        } else if let fallbackFrame {
            targetOrigin = Self.defaultOrigin(size: Self.panelSize, in: fallbackFrame)
        } else {
            targetOrigin = .zero
        }

        isPositioningProgrammatically = true
        panel.setFrameOrigin(targetOrigin)
        lastReportedOrigin = targetOrigin
        isPositioningProgrammatically = false

        isVisible = true
        panel.orderFrontRegardless()
    }

    func hide() {
        isVisible = false
        panel?.orderOut(nil)
    }

    func toggle(savedOrigin: CodablePoint?) {
        if isVisible {
            hide()
        } else {
            show(savedOrigin: savedOrigin)
        }
    }

    static func clampedOrigin(
        _ origin: CGPoint,
        size: CGSize,
        visibleFrames: [CGRect],
        fallbackScreenFrame: CGRect?
    ) -> CGPoint {
        guard !visibleFrames.isEmpty else {
            return origin
        }

        guard origin.x.isFinite && origin.y.isFinite else {
            if let fallback = fallbackScreenFrame ?? visibleFrames.first {
                return defaultOrigin(size: size, in: fallback)
            }
            return origin
        }

        let panelRect = CGRect(origin: origin, size: size)

        if visibleFrames.contains(where: { $0.contains(panelRect) }) {
            return origin
        }

        var bestFrame: CGRect?
        var bestIntersectionArea: CGFloat = 0

        for frame in visibleFrames {
            let intersection = frame.intersection(panelRect)
            if !intersection.isNull && !intersection.isEmpty {
                let area = intersection.width * intersection.height
                if area > bestIntersectionArea {
                    bestIntersectionArea = area
                    bestFrame = frame
                }
            }
        }

        if let bestFrame {
            return clamp(origin, size: size, within: bestFrame)
        }

        if let fallbackScreenFrame {
            return defaultOrigin(size: size, in: fallbackScreenFrame)
        }

        let panelCenter = CGPoint(x: panelRect.midX, y: panelRect.midY)
        guard let nearestFrame = visibleFrames.min(by: {
            squaredDistance(from: panelCenter, to: $0) < squaredDistance(from: panelCenter, to: $1)
        }) else {
            return origin
        }

        return clamp(origin, size: size, within: nearestFrame)
    }

    nonisolated func windowDidMove(_ notification: Notification) {
        MainActor.assumeIsolated {
            guard let movedWindow = notification.object as? NSWindow,
                  movedWindow === self.panel else {
                return
            }
            self.handleMoved(to: movedWindow.frame.origin)
        }
    }

    nonisolated func windowWillClose(_ notification: Notification) {
        MainActor.assumeIsolated {
            guard let closedWindow = notification.object as? NSWindow,
                  closedWindow === self.panel else {
                return
            }
            self.isVisible = false
        }
    }

    private func ensurePanel() -> NSPanel {
        if let panel {
            return panel
        }

        let rect = NSRect(origin: .zero, size: Self.panelSize)
        let panel = NSPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.delegate = self

        let rootView = FloatingWidgetView(
            appState: appState,
            onClose: { [weak self] in
                self?.hide()
            }
        )
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = rect
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hostingView

        self.panel = panel
        return panel
    }

    private func handleMoved(to origin: CGPoint) {
        guard isVisible, !isPositioningProgrammatically else { return }
        guard origin.x.isFinite && origin.y.isFinite else { return }
        guard lastReportedOrigin != origin else { return }
        lastReportedOrigin = origin
        onOriginChange?(CodablePoint(x: Double(origin.x), y: Double(origin.y)))
    }

    private static func defaultOrigin(size: CGSize, in frame: CGRect) -> CGPoint {
        let ideal = CGPoint(
            x: frame.maxX - size.width - defaultInset,
            y: frame.maxY - size.height - defaultInset
        )
        return clamp(ideal, size: size, within: frame)
    }

    private static func clamp(_ origin: CGPoint, size: CGSize, within frame: CGRect) -> CGPoint {
        let minX = frame.minX
        let maxX = max(frame.minX, frame.maxX - size.width)
        let minY = frame.minY
        let maxY = max(frame.minY, frame.maxY - size.height)
        return CGPoint(
            x: min(max(origin.x, minX), maxX),
            y: min(max(origin.y, minY), maxY)
        )
    }

    private static func squaredDistance(from point: CGPoint, to rect: CGRect) -> CGFloat {
        let clampedX = min(max(point.x, rect.minX), rect.maxX)
        let clampedY = min(max(point.y, rect.minY), rect.maxY)
        let dx = point.x - clampedX
        let dy = point.y - clampedY
        return dx * dx + dy * dy
    }
}
