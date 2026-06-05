import AppKit
import SwiftUI

/// Geometry of the built-in notch (or a sensible fake on non-notched displays).
struct NotchMetrics {
    let screen: NSScreen
    let notchWidth: CGFloat
    let notchHeight: CGFloat

    static func current() -> NotchMetrics {
        // Prefer a screen that actually has a notch.
        let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 })
            ?? NSScreen.main
            ?? NSScreen.screens[0]

        let topInset = screen.safeAreaInsets.top
        let height = topInset > 0 ? topInset : 32

        // auxiliaryTopLeft/Right areas flank the notch; the gap between them is it.
        var width: CGFloat = 200
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            width = screen.frame.width - left.width - right.width
            if width < 80 { width = 200 } // no real notch -> fake pill
        }
        return NotchMetrics(screen: screen, notchWidth: width, notchHeight: height)
    }
}

/// A borderless, non-activating panel that floats above the menu bar at the notch.
final class NotchPanel: NSPanel {
    init(metrics: NotchMetrics, expandedSize: CGSize) {
        super.init(
            contentRect: NSRect(origin: .zero, size: expandedSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar + 1          // above the menu bar / notch
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Pin the window centered under the notch, anchored to the very top.
    func reposition(metrics: NotchMetrics, size: CGSize) {
        let f = metrics.screen.frame
        let x = f.midX - size.width / 2
        let y = f.maxY - size.height        // top-anchored (global coords, origin bottom-left)
        setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }
}
