@preconcurrency import ApplicationServices

enum AccessibilityPermission {
    static var granted: Bool { AXIsProcessTrusted() }

    @MainActor static func request() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }
}
