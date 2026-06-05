import Foundation

/// Resolves a Claude Code session id to its running PID by scanning
/// ~/.claude/sessions (so a toast can focus the right terminal on click).
enum SessionLookup {
    static func pid(forSessionId sessionId: String) -> Int? {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude/sessions")
        guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        else { return nil }

        for file in files where file.pathExtension == "json" {
            guard let data = try? Data(contentsOf: file),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  obj["sessionId"] as? String == sessionId,
                  let pid = obj["pid"] as? Int
            else { continue }
            return pid
        }
        return nil
    }
}
