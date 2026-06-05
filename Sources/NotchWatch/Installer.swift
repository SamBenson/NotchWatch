import Foundation

/// On launch, makes the host machine ready: writes the hook emitter script and
/// merges the Stop/Notification hooks into ~/.claude/settings.json. Idempotent —
/// it only writes when something is missing, so it's safe to run every launch.
enum Installer {
    private static var home: URL { FileManager.default.homeDirectoryForCurrentUser }
    private static var notchDir: URL { home.appending(path: ".claude/notchwatch") }
    private static var emitScript: URL { notchDir.appending(path: "emit.sh") }
    private static var settings: URL { home.appending(path: ".claude/settings.json") }

    /// The command both hooks invoke (string so $HOME expands per-user).
    static let hookCommand = "$HOME/.claude/notchwatch/emit.sh"

    private static let emitContents = """
    #!/bin/bash
    # Appends the Claude Code hook payload (stdin JSON) as one compact line.
    exec python3 -c 'import sys,json,os
    p=os.path.expanduser("~/.claude/notchwatch/events.jsonl")
    try:
        d=json.load(sys.stdin)
    except Exception:
        sys.exit(0)
    with open(p,"a") as f:
        f.write(json.dumps(d)+"\\n")'

    """

    static func run() {
        ensureEmitScript()
        ensureHooks()
    }

    // MARK: emit.sh

    private static func ensureEmitScript() {
        try? FileManager.default.createDirectory(at: notchDir, withIntermediateDirectories: true)

        let existing = try? String(contentsOf: emitScript, encoding: .utf8)
        if existing != emitContents {
            try? emitContents.write(to: emitScript, atomically: true, encoding: .utf8)
        }
        // Always make sure it's executable.
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: emitScript.path)
    }

    // MARK: settings.json hooks

    private static func ensureHooks() {
        var root: [String: Any] = [:]
        if let data = try? Data(contentsOf: settings),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            root = obj
        }

        var hooks = root["hooks"] as? [String: Any] ?? [:]
        var changed = false

        for event in ["Stop", "Notification"] {
            var groups = hooks[event] as? [[String: Any]] ?? []
            if !containsOurCommand(groups) {
                groups.append(["hooks": [["type": "command", "command": hookCommand]]])
                hooks[event] = groups
                changed = true
            }
        }

        guard changed else { return }     // nothing to do; leave the file untouched
        root["hooks"] = hooks

        if let data = try? JSONSerialization.data(withJSONObject: root,
                                                  options: [.prettyPrinted, .withoutEscapingSlashes]) {
            try? FileManager.default.createDirectory(
                at: settings.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: settings)
        }
    }

    private static func containsOurCommand(_ groups: [[String: Any]]) -> Bool {
        for group in groups {
            guard let inner = group["hooks"] as? [[String: Any]] else { continue }
            for hook in inner {
                if let cmd = hook["command"] as? String, cmd.contains("notchwatch/emit.sh") {
                    return true
                }
            }
        }
        return false
    }
}
