import SwiftUI

struct NotchContentView: View {
    @ObservedObject var ui: UIState
    @ObservedObject var mascot: MascotPlayer
    let metrics: NotchMetrics
    let onSelect: (ToastItem) -> Void

    private let cornerRadius: CGFloat = 10
    private var mascotBase: CGFloat { metrics.notchHeight + 8 }
    private var panelWidth: CGFloat { max(400, metrics.notchWidth + 240) }   // matches AppDelegate

    /// Where each animation sits relative to the window. `peek` emerges low at the
    /// right edge; `peak_top` hangs its head down, centered, just below the notch.
    private struct MascotLayout { let alignment: Alignment; let dx: CGFloat; let dy: CGFloat; let scale: CGFloat }
    private func layout(for prefix: String?) -> MascotLayout {
        switch prefix {
        case "peaktop":
            // Center it halfway between the popup's left edge and the notch's left edge.
            let size = mascotBase * 1.2375
            let leftOfNotch = panelWidth / 2 - metrics.notchWidth / 2
            return MascotLayout(alignment: .topLeading, dx: leftOfNotch / 2 - size / 2, dy: 0, scale: 1.2375)
        default:
            return MascotLayout(alignment: .topTrailing, dx: 0, dy: -17, scale: 1.2375)
        }
    }

    var body: some View {
        let lay = layout(for: mascot.currentPrefix)
        return VStack(spacing: 0) {
            Color.clear.frame(height: metrics.notchHeight)  // clearance for the physical notch
            ForEach(ui.items) { item in
                ToastRow(item: item, onSelect: onSelect)
                if item.id != ui.items.last?.id {
                    Divider().overlay(.white.opacity(0.08)).padding(.horizontal, 14)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(NotchShape(cornerRadius: cornerRadius).fill(.black))
        .clipShape(NotchShape(cornerRadius: cornerRadius))
        .overlay(alignment: lay.alignment) {
            if let f = mascot.frame {
                Image(nsImage: f)
                    .interpolation(.none)   // crisp pixel art
                    .resizable()
                    .frame(width: mascotBase * lay.scale, height: mascotBase * lay.scale)
                    .offset(x: lay.dx, y: lay.dy)
                    .allowsHitTesting(false)
            }
        }
    }
}

private struct ToastRow: View {
    let item: ToastItem
    let onSelect: (ToastItem) -> Void
    @State private var hot = false

    private var tint: Color { item.kind == .needsInput ? .blue : .green }
    private var symbol: String {
        item.kind == .needsInput ? "bell.badge.fill" : "checkmark.circle.fill"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .foregroundStyle(tint)
                .padding(.top, 1)
                .shadow(color: tint.opacity(0.7), radius: item.kind == .needsInput ? 4 : 0)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.project)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(item.kind == .needsInput ? "needs input" : "done")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(tint.opacity(0.9))
                }
                Text(item.line.isEmpty ? "…" : item.line)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(hot ? Color.white.opacity(0.08) : .clear)
        .contentShape(Rectangle())
        .onTapGesture { onSelect(item) }
        .onHover { hot = $0 }
    }
}

/// Rectangle with square top corners and rounded bottom corners, so it merges
/// flush with the screen edge above the notch.
struct NotchShape: Shape {
    let cornerRadius: CGFloat
    func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius, rect.height / 2)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addArc(center: CGPoint(x: rect.maxX - r, y: rect.maxY - r),
                 radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addArc(center: CGPoint(x: rect.minX + r, y: rect.maxY - r),
                 radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.closeSubpath()
        return p
    }
}
