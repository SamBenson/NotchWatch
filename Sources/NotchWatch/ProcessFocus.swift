import AppKit

enum ProcessFocus {
    /// Walk up the process tree from a `claude` PID until we reach the owning
    /// GUI app (Terminal, iTerm, Ghostty, WezTerm…) and bring it to the front.
    /// We can't target the exact tab, but we surface the right window.
    @MainActor
    static func focusTerminal(forPID pid: Int) {
        var current = pid_t(pid)
        var hops = 0
        while current > 1 && hops < 24 {
            if let app = NSRunningApplication(processIdentifier: current),
               app.activationPolicy == .regular {
                app.activate()
                return
            }
            guard let parent = parentPID(of: current), parent != current else { break }
            current = parent
            hops += 1
        }
    }

    private static func parentPID(of pid: pid_t) -> pid_t? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        let result = mib.withUnsafeMutableBufferPointer { buf in
            sysctl(buf.baseAddress, UInt32(buf.count), &info, &size, nil, 0)
        }
        guard result == 0, size > 0 else { return nil }
        return info.kp_eproc.e_ppid
    }
}
