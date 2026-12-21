import AppKit

@MainActor final class GlobalMouseMonitor {
    private var token: Any?
    static let allowed = ["com.apple.TextEdit", "com.apple.Safari", "com.google.Chrome", "com.microsoft.edgemac", "com.apple.Preview", "net.qihoo.360browser"]

    func start(_ handle: @escaping @MainActor (Target?) -> Void) {
        guard token == nil else { return }
        token = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp, .rightMouseDown]) { event in
            MainActor.assumeIsolated {
                guard event.type == .leftMouseUp, event.clickCount == 2,
                      let app = NSWorkspace.shared.frontmostApplication,
                      let bundle = app.bundleIdentifier, Self.allowed.contains(bundle)
                else { handle(nil); return }
                handle(Target(pid: app.processIdentifier, bundle: bundle, point: NSEvent.mouseLocation))
            }
        }
    }

    func stop() {
        if let token { NSEvent.removeMonitor(token) }
        token = nil
    }
}
