import AppKit
import Combine

/// Plays a Claude mascot animation that peeks out at the edge of the notch panel.
/// Each animation is a sequence of `<prefix>_NN.png` frames bundled in Resources;
/// frame 00 is hidden, the sequence emerges and settles, holds on the final pose,
/// then reverses back behind. `play` picks one of the registered animations at
/// random. To add another, drop its frames in and add its prefix to `prefixes`.
@MainActor
final class MascotPlayer: ObservableObject {
    private struct Animation {
        let prefix: String
        let frames: [NSImage]
        let reverse: Bool   // play back to hidden, or just end on the final frame
    }

    /// Animations to choose from: frame-name prefix + whether to reverse at the end.
    private static let configs: [(prefix: String, reverse: Bool)] = [
        ("peek", true),
        ("peaktop", false),
    ]

    /// Current frame to render, or nil when at rest (nothing to draw).
    @Published private(set) var frame: NSImage?
    /// Prefix of the animation currently playing, so the view can lay it out.
    @Published private(set) var currentPrefix: String?
    private(set) var isPlaying = false

    private let animations: [Animation]
    private var frames: [NSImage] = []
    private var sequence: [Int] = []
    private var step = 0
    private var timer: Timer?
    private var completion: (() -> Void)?

    private let interval: TimeInterval = 0.05   // ~20fps motion
    private let peakHoldTicks = 5                // ~0.25s pause before reversing

    init() {
        animations = Self.configs.compactMap { config in
            let frames = Self.loadFrames(prefix: config.prefix)
            return frames.count > 1 ? Animation(prefix: config.prefix, frames: frames, reverse: config.reverse) : nil
        }
    }

    /// Loads `<prefix>_00.png`, `<prefix>_01.png`, … until the next is missing.
    private static func loadFrames(prefix: String) -> [NSImage] {
        var imgs: [NSImage] = []
        var i = 0
        while let url = Bundle.module.url(forResource: String(format: "%@_%02d", prefix, i), withExtension: "png"),
              let img = NSImage(contentsOf: url) {
            imgs.append(img)
            i += 1
        }
        return imgs
    }

    func play(completion: @escaping () -> Void) {
        guard let chosen = animations.randomElement() else { return }
        start(chosen, completion: completion)
    }

    private func start(_ chosen: Animation, completion: @escaping () -> Void) {
        guard !isPlaying else { return }
        self.completion = completion
        frames = chosen.frames
        let last = frames.count - 1
        // Emerge and settle (0→last); reversing animations hold on the final pose
        // then retreat back behind.
        sequence = Array(0...last)
        if chosen.reverse {
            sequence += Array(repeating: last, count: peakHoldTicks)
            sequence += Array((0..<last).reversed())
        }
        step = 0
        isPlaying = true
        currentPrefix = chosen.prefix
        frame = frames[0]
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        step += 1
        guard step < sequence.count else { finish(); return }
        frame = frames[sequence[step]]
    }

    private func finish() {
        timer?.invalidate()
        timer = nil
        isPlaying = false
        frame = nil
        currentPrefix = nil
        let done = completion
        completion = nil
        done?()
    }
}
