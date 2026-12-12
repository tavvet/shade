import Darwin

/// A fail-closed source for implicit file links, separate from OSC 7/UI context.
/// Only a foreground system shell is recognized. Custom shells, multiplexers,
/// foreground commands and incompletely inspected trees get no fallback.
/// Process inspection is not atomic: rechecking reduces, but cannot eliminate,
/// races with exec, job creation, or chdir after the final check.
enum TrustedLinkDirectory {
    struct State: Equatable {
        var running: Bool
        var pid: pid_t
        var foregroundGroup: pid_t?
    }

    struct ShellIdentity: Equatable {
        var path: String
        var group: pid_t
        var startedSeconds: UInt64
        var startedMicroseconds: UInt64
        var backgroundProcesses: [String] = []
    }

    /// Match SwiftTerm's unsafe-character check on the raw directory.
    /// Converting a path to a file URL can percent-encode these scalars.
    static func isValidPath(_ path: String) -> Bool {
        path.hasPrefix("/") && !path.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x00...0x1F, 0x7F...0x9F, 0x061C, 0x200B...0x200F,
                 0x2028...0x202E, 0x2066...0x2069, 0xFEFF:
                return true
            default:
                return false
            }
        }
    }

    static func read(
        state: () -> State?,
        inspect: (pid_t) -> ShellIdentity? = ProcessTree.idleLocalShell,
        cwd: (pid_t) -> String? = ProcessCwd.read
    ) -> String? {
        guard let before = state(), before.running, before.pid > 0,
              before.foregroundGroup == before.pid,
              let identity = inspect(before.pid),
              identity.group == before.pid,
              let directory = cwd(before.pid), isValidPath(directory),
              inspect(before.pid) == identity,
              state() == before else { return nil }
        return directory
    }
}
