import ApplicationServices
import Foundation

struct AccessibilityTextCapture: TextCaptureService {
    private let queue = DispatchQueue(label: "LexiFlow.selection")
    let primaryHeight: CGFloat

    func read(_ target: Target) async -> Selection {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: inspect(target)) }
        }
    }

    private func attribute(_ node: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(node, name as CFString, &value) == .success else { return nil }
        return value
    }

    private func element(_ node: AXUIElement, _ name: String) -> AXUIElement? {
        guard let value = attribute(node, name), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private func safe(_ node: AXUIElement) -> Bool {
        guard let role = attribute(node, kAXRoleAttribute) as? String,
              !["AXTextField", "AXComboBox", "AXSecureTextField"].contains(role) else { return false }
        return attribute(node, kAXSubroleAttribute) as? String != kAXSecureTextFieldSubrole
    }

    private func inspect(_ target: Target) -> Selection {
        guard AXIsProcessTrusted() else { return .blocked }
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.2)
        let deadline = ContinuousClock.now + .milliseconds(450)
        let app = AXUIElementCreateApplication(target.pid)
        // Chromium may expose only the scroll area until a client requests web accessibility.
        if ["com.microsoft.edgemac", "com.google.Chrome", "net.qihoo.360browser"].contains(target.bundle),
           attribute(app, "AXManualAccessibility") as? Bool != true {
            AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        }
        var hit: AXUIElement?
        guard let focused = element(app, kAXFocusedUIElementAttribute), safe(focused),
              AXUIElementCopyElementAtPosition(app, Float(target.point.x), Float(primaryHeight - target.point.y), &hit) == .success,
              var node = hit else { return .blocked }

        if attribute(node, kAXRoleAttribute) as? String == "AXScrollArea" {
            return .warmingUp
        }
        var candidates = [AXUIElement]()
        // Study4 nests passage text 14 levels deep. Keep both depth and time bounded.
        for _ in 0..<32 {
            guard ContinuousClock.now < deadline, safe(node) else { return .blocked }
            candidates.append(node)
            if CFEqual(node, focused) || attribute(node, kAXRoleAttribute) as? String == "AXWebArea" { break }
            guard let parent = element(node, kAXParentAttribute) else { break }
            node = parent
        }
        guard candidates.contains(where: { CFEqual($0, focused) }) ||
                attribute(node, kAXRoleAttribute) as? String == "AXWebArea" else { return .blocked }
        for item in candidates {
            guard ContinuousClock.now < deadline else { return .blocked }
            if let text = attribute(item, kAXSelectedTextAttribute) as? String, !text.isEmpty {
                return .found(text, sentence(item, text))
            }
            if let range = attribute(item, kAXSelectedTextRangeAttribute),
               CFGetTypeID(range) == AXValueGetTypeID() {
                var bounds = CFRange()
                var result: CFTypeRef?
                if AXValueGetValue(range as! AXValue, .cfRange, &bounds),
                   (1...150).contains(bounds.length),
                   AXUIElementCopyParameterizedAttributeValue(item, kAXStringForRangeParameterizedAttribute as CFString, range, &result) == .success,
                   let text = result as? String { return .found(text, sentence(item, text)) }
            }
        }
        guard let first = candidates.first, CFEqual(node, focused),
              ["AXStaticText", "AXTextArea", "AXWebArea"].contains(attribute(first, kAXRoleAttribute) as? String ?? "")
        else { return .blocked }
        return .unsupported
    }

    private func sentence(_ item: AXUIElement, _ selected: String) -> String? {
        guard attribute(item, kAXRoleAttribute) as? String == "AXStaticText",
              let fragment = attribute(item, kAXValueAttribute) as? String else { return nil }
        return SentenceContext.extract(selected, from: fragment)
    }
}
