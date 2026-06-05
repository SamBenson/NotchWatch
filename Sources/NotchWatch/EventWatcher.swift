import Foundation

/// One hook event emitted by Claude Code (Stop, Notification, …).
struct ClaudeEvent {
    let kind: String            // hook_event_name
    let cwd: String
    let sessionId: String
    let message: String?                // Notification text
    let lastAssistantMessage: String?   // Stop: the final assistant message
    let transcriptPath: String?

    var project: String {
        let name = (cwd as NSString).lastPathComponent
        return name.isEmpty ? cwd : name
    }
}

/// Watches ~/.claude/notchwatch/events.jsonl for appended hook events using a
/// DispatchSource (no polling). New lines are parsed and handed to `onEvent`.
final class EventWatcher {
    var onEvent: ((ClaudeEvent) -> Void)?

    static var eventsURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: ".claude/notchwatch/events.jsonl")
    }

    private let url = EventWatcher.eventsURL
    private var fd: Int32 = -1
    private var source: DispatchSourceFileSystemObject?
    private var offset: UInt64 = 0

    func start() {
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
        openAndWatch(skipExisting: true)
    }

    private func openAndWatch(skipExisting: Bool) {
        fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }

        offset = skipExisting ? ((try? FileHandle(forReadingFrom: url).seekToEnd()) ?? 0) : 0

        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .delete, .rename],
            queue: .main
        )
        src.setEventHandler { [weak self] in
            guard let self else { return }
            let flags = src.data
            if flags.contains(.delete) || flags.contains(.rename) {
                self.reopen()
            } else {
                self.drain()
            }
        }
        src.setCancelHandler { [weak self] in
            if let fd = self?.fd, fd >= 0 { close(fd) }
            self?.fd = -1
        }
        source = src
        src.resume()
        if !skipExisting { drain() }
    }

    private func reopen() {
        source?.cancel()
        source = nil
        // The file was rotated/removed; recreate and read from the top.
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
        openAndWatch(skipExisting: false)
    }

    private func drain() {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? handle.close() }
        try? handle.seek(toOffset: offset)
        guard let data = try? handle.readToEnd(), !data.isEmpty else { return }
        offset += UInt64(data.count)

        for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
            guard let d = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any]
            else { continue }
            onEvent?(ClaudeEvent(
                kind: obj["hook_event_name"] as? String ?? "",
                cwd: obj["cwd"] as? String ?? "",
                sessionId: obj["session_id"] as? String ?? "",
                message: obj["message"] as? String,
                lastAssistantMessage: obj["last_assistant_message"] as? String,
                transcriptPath: obj["transcript_path"] as? String
            ))
        }
    }
}
