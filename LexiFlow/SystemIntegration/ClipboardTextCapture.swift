import AppKit
import Carbon.HIToolbox

@MainActor final class ClipboardTextCapture {
    private var busy = false

    func read(target: Target, valid: () -> Bool) async -> String? {
        guard !busy, CGPreflightPostEventAccess(), valid() else { return nil }
        busy = true
        defer { busy = false }
        let board = NSPasteboard.general
        if #available(macOS 15.4, *), board.accessBehavior == .alwaysDeny { return nil }
        guard let snapshot = ClipboardSnapshot(board),
              let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: false),
              valid(), board.changeCount == snapshot.revision else { return nil }
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.postToPid(target.pid)
        up.postToPid(target.pid)

        // Once copy has been posted, finish cleanup even if the caller is cancelled.
        return await Task { @MainActor () -> String? in
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(20))
                let revision = board.changeCount
                if revision == snapshot.revision { continue }
                guard revision == snapshot.revision + 1,
                      NSWorkspace.shared.frontmostApplication?.processIdentifier == target.pid,
                      board.string(forType: .string) != nil else {
                    if NSWorkspace.shared.frontmostApplication?.processIdentifier == target.pid {
                        _ = snapshot.restore(board, after: revision)
                    }
                    return nil
                }
                guard let text = board.string(forType: .string),
                      snapshot.restore(board, after: revision) else { return nil }
                return CaptureSelectedText.validate(text)
            }
            return nil
        }.value
    }
}
