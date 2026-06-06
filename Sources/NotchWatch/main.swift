import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let events = EventWatcher()
    private let ui = UIState()
    private let mascot = MascotPlayer()
    private var menuBar: MenuBarController!
    private var panel: NotchPanel!
    private var metrics = NotchMetrics.current()
    private let peekChance = 0.35   // odds the mascot peeks on a given toast
    private let peekDelay: TimeInterval = 0.45   // let the panel finish opening first
    private var peekArmed = false   // peek requested; keep the panel open through it

    private var items: [ToastItem] = []                 // newest first
    private var timers: [String: Timer] = [:]           // per-session expiry
    private var isHovering = false
    private var hoverOutTimer: Timer?
    private let toastDuration: TimeInterval = 10.0
    private let hoverOutGrace: TimeInterval = 1.0

    func applicationDidFinishLaunching(_ notification: Notification) {
        Installer.run()    // first-run: write emit.sh + merge hooks (idempotent)
        menuBar = MenuBarController()   // status item: Open at Login / Quit

        events.onEvent = { [weak self] event in self?.handle(event) }
        events.start()

        panel = NotchPanel(metrics: metrics, expandedSize: maxSize())
        let content = NotchContentView(ui: ui, mascot: mascot, metrics: metrics) { [weak self] item in
            self?.focus(item)
        }
        let host = HoverHostingView(rootView: content)
        host.onEnter = { [weak self] in self?.hoverIn() }
        host.onExit  = { [weak self] in self?.hoverOut() }
        panel.contentView = host

        apply(animated: false)
    }

    /// Open the panel, then (after it has settled) start the mascot animation so it
    /// doesn't begin mid-stride while the panel is still sliding open.
    private func triggerPeek() {
        guard !mascot.isPlaying, !peekArmed else { return }
        peekArmed = true
        apply()   // bring the panel up first
        Timer.scheduledTimer(withTimeInterval: peekDelay, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.mascot.play { [weak self] in self?.peekArmed = false; self?.apply() }
                self.apply()
            }
        }
    }

    // MARK: Events → toasts

    private func handle(_ event: ClaudeEvent) {
        let item: ToastItem
        switch event.kind {
        case "Notification":
            item = ToastItem(sessionId: event.sessionId, project: event.project,
                             line: event.message ?? "needs your input", kind: .needsInput)
        case "Stop":
            let line = firstLine(event.lastAssistantMessage)
                ?? event.transcriptPath.map(Transcript.lastLine(path:))
                ?? ""
            item = ToastItem(sessionId: event.sessionId, project: event.project,
                             line: line, kind: .done)
        default:
            return  // ignore SubagentStop and others (main agent still busy)
        }
        showToast(item)
    }

    private func showToast(_ item: ToastItem) {
        // Replace any existing toast for the same session, surface it on top.
        items.removeAll { $0.sessionId == item.sessionId }
        items.insert(item, at: 0)
        scheduleExpiry(for: item.sessionId)
        apply()
        if Double.random(in: 0..<1) < peekChance {
            triggerPeek()
        }
    }

    private func scheduleExpiry(for sessionId: String) {
        timers[sessionId]?.invalidate()
        // While hovering, keep toasts up until the cursor leaves.
        guard !isHovering else { timers[sessionId] = nil; return }
        timers[sessionId] = Timer.scheduledTimer(withTimeInterval: toastDuration, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.dismiss(sessionId) }
        }
    }

    // MARK: Hover — keep open while reading, close immediately on exit.

    private func hoverIn() {
        isHovering = true
        hoverOutTimer?.invalidate()
        hoverOutTimer = nil
        timers.values.forEach { $0.invalidate() }
        timers.removeAll()
    }

    private func hoverOut() {
        isHovering = false
        // Brief grace period so a quick re-hover keeps it open.
        hoverOutTimer?.invalidate()
        hoverOutTimer = Timer.scheduledTimer(withTimeInterval: hoverOutGrace, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isHovering else { return }
                self.items.removeAll()
                self.timers.values.forEach { $0.invalidate() }
                self.timers.removeAll()
                self.apply()
            }
        }
    }

    private func dismiss(_ sessionId: String) {
        items.removeAll { $0.sessionId == sessionId }
        timers[sessionId]?.invalidate()
        timers[sessionId] = nil
        apply()
    }

    /// First non-empty line of a (possibly multi-line markdown) message.
    private func firstLine(_ text: String?) -> String? {
        guard let text else { return nil }
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let t = line.trimmingCharacters(in: .whitespaces)
            if !t.isEmpty { return t }
        }
        return nil
    }

    private func focus(_ item: ToastItem) {
        if let pid = SessionLookup.pid(forSessionId: item.sessionId) {
            ProcessFocus.focusTerminal(forPID: pid)
        }
    }

    // MARK: Presentation

    private func apply(animated: Bool = true) {
        ui.items = items

        let peeking = mascot.isPlaying || peekArmed
        let target = frame(for: size(forCount: items.count))
        if items.isEmpty && !peeking {
            // Retract to the notch, then hide entirely.
            animate(to: target, animated: animated && panel.isVisible) { [weak self] in
                self?.panel.orderOut(nil)
            }
        } else {
            // Originate from a notch-sized element at top-center, then grow out.
            if !panel.isVisible {
                panel.setFrame(frame(for: size(forCount: 0)), display: false)
                panel.orderFrontRegardless()
            }
            animate(to: target, animated: animated)
        }
    }

    private func animate(to target: NSRect, animated: Bool, completion: (() -> Void)? = nil) {
        guard animated else { panel.setFrame(target, display: true); completion?(); return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.32
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(target, display: true)
        }, completionHandler: completion)
    }

    // MARK: Geometry

    private var panelWidth: CGFloat { max(400, metrics.notchWidth + 240) }

    private func size(forCount count: Int) -> CGSize {
        guard count > 0 else {
            return CGSize(width: metrics.notchWidth, height: metrics.notchHeight)  // notch origin
        }
        let height = metrics.notchHeight + CGFloat(count) * 52 + 8
        return CGSize(width: panelWidth, height: min(height, 540))
    }

    private func maxSize() -> CGSize { CGSize(width: panelWidth, height: 540) }

    private func frame(for size: CGSize) -> NSRect {
        let f = metrics.screen.frame
        return NSRect(x: f.midX - size.width / 2, y: f.maxY - size.height,
                      width: size.width, height: size.height)
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
