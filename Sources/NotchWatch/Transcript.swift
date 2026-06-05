import Foundation

/// Reads the last meaningful line from a Claude Code transcript JSONL.
enum Transcript {
    static func lastLine(path: String) -> String {
        let url = URL(fileURLWithPath: path)
        guard let chunk = tail(url, bytes: 64_000) else { return "" }

        for raw in chunk.split(separator: "\n").reversed() {
            guard let data = raw.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let msg = obj["message"] as? [String: Any],
                  let role = msg["role"] as? String
            else { continue }

            if let summary = describe(content: msg["content"], role: role) {
                return summary
            }
        }
        return ""
    }

    private static func describe(content: Any?, role: String) -> String? {
        if let text = content as? String {
            let t = text.collapsed
            return t.isEmpty ? nil : t
        }
        guard let blocks = content as? [[String: Any]] else { return nil }

        for block in blocks.reversed() {
            switch block["type"] as? String {
            case "text":
                if let t = (block["text"] as? String)?.collapsed, !t.isEmpty { return t }
            case "tool_use":
                let name = (block["name"] as? String) ?? "tool"
                if let hint = toolHint(name: name, input: block["input"] as? [String: Any]) {
                    return "⚙ \(name) — \(hint)"
                }
                return "⚙ \(name)"
            case "thinking":
                return "✶ thinking…"
            default:
                continue
            }
        }
        return nil
    }

    private static func toolHint(name: String, input: [String: Any]?) -> String? {
        guard let input else { return nil }
        switch name {
        case "Bash":
            return (input["description"] as? String) ?? (input["command"] as? String)
        case "Read", "Edit", "Write":
            if let p = input["file_path"] as? String { return (p as NSString).lastPathComponent }
            return nil
        default:
            return input["description"] as? String
        }
    }

    private static func tail(_ url: URL, bytes: Int) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        let start = size > UInt64(bytes) ? size - UInt64(bytes) : 0
        try? handle.seek(toOffset: start)
        guard let data = try? handle.readToEnd() else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
}

private extension String {
    var collapsed: String {
        replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
