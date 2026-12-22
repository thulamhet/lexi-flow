import AppKit

@MainActor final class GlobalMouseMonitor {
    private var token: Any?
    private var startPoint: Target?

    static func selectionStart(from start: Target?, to end: Target, option: Bool) -> Target? {
        guard option, let start, start.pid == end.pid, start.bundle == end.bundle,
              hypot(end.point.x - start.point.x, end.point.y - start.point.y) >= 5 else { return nil }
        return Target(pid: start.pid, bundle: start.bundle, point: start.point, isDrag: true)
    }
    static let allowed = ["com.apple.TextEdit", "com.apple.Safari", "com.google.Chrome", "com.microsoft.edgemac", "com.apple.Preview", "net.qihoo.360browser"]

    func start(_ handle: @escaping @MainActor (Target?) -> Void) {
        guard token == nil else { return }
        token = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self else { return }
                let previous = self.startPoint
                self.startPoint = nil
                guard event.type != .rightMouseDown,
                      let app = NSWorkspace.shared.frontmostApplication,
                      let bundle = app.bundleIdentifier, Self.allowed.contains(bundle)
                else { handle(nil); return }
                let target = Target(pid: app.processIdentifier, bundle: bundle, point: NSEvent.mouseLocation)
                if event.type == .leftMouseDown {
                    self.startPoint = target
                    handle(nil)
                } else if event.clickCount == 2 {
                    handle(target)
                } else if event.clickCount == 1 {
                    handle(Self.selectionStart(from: previous, to: target, option: event.modifierFlags.contains(.option)))
                }
            }
        }
    }

    func stop() {
        if let token { NSEvent.removeMonitor(token) }
        token = nil
        startPoint = nil
    }
}
