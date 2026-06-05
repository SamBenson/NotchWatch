import SwiftUI

struct ToastItem: Identifiable, Equatable {
    enum Kind: Equatable { case done, needsInput }

    let sessionId: String       // also the identity (repeat events replace)
    let project: String
    let line: String
    let kind: Kind

    var id: String { sessionId }
}

@MainActor
final class UIState: ObservableObject {
    @Published var items: [ToastItem] = []
}

/// NSHostingView with mouse enter/exit tracking via an NSTrackingArea, so hover
/// detection is independent of the SwiftUI view tree.
final class HoverHostingView<Content: View>: NSHostingView<Content> {
    var onEnter: (() -> Void)?
    var onExit: (() -> Void)?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self
        ))
    }

    override func mouseEntered(with event: NSEvent) { onEnter?() }
    override func mouseExited(with event: NSEvent) { onExit?() }
}
