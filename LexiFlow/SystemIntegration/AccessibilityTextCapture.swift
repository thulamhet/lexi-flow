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
        let chromium = ["com.microsoft.edgemac", "com.google.Chrome", "net.qihoo.360browser"].contains(target.bundle)
        if chromium, attribute(app, "AXManualAccessibility") as? Bool != true,
           attribute(app, "AXEnhancedUserInterface") as? Bool != true {
            if AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue) != .success {
                AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
            }
        }
        guard let focused = element(app, kAXFocusedUIElementAttribute) else {
            return chromium ? .warmingUp : .blocked
        }
        var hit: AXUIElement?
        guard safe(focused),
              AXUIElementCopyElementAtPosition(app, Float(target.point.x), Float(primaryHeight - target.point.y), &hit) == .success,
              var node = hit else { return .blocked }

        if attribute(node, kAXRoleAttribute) as? String == "AXScrollArea" {
            guard attribute(focused, kAXRoleAttribute) as? String == "AXWebArea",
                  let parent = element(focused, kAXParentAttribute), CFEqual(parent, node),
                  let text = attribute(focused, kAXSelectedTextAttribute) as? String,
                  !text.isEmpty else { return .warmingUp }
            return .found(text, sentence(focused, text, deadline))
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
        if CFEqual(node, focused),
           attribute(focused, kAXRoleAttribute) as? String == "AXWebArea",
           let text = attribute(focused, kAXSelectedTextAttribute) as? String, !text.isEmpty {
            let context = sentence(focused, text, deadline) ?? candidates.first.flatMap { sentence($0, text, deadline) }
            return .found(text, context)
        }
        for item in candidates {
            guard ContinuousClock.now < deadline else { return .blocked }
            if let text = attribute(item, kAXSelectedTextAttribute) as? String, !text.isEmpty {
                return .found(text, sentence(item, text, deadline))
            }
            if let range = attribute(item, kAXSelectedTextRangeAttribute),
               CFGetTypeID(range) == AXValueGetTypeID() {
                var bounds = CFRange()
                var result: CFTypeRef?
                if AXValueGetValue(range as! AXValue, .cfRange, &bounds),
                   (1...150).contains(bounds.length),
                   AXUIElementCopyParameterizedAttributeValue(item, kAXStringForRangeParameterizedAttribute as CFString, range, &result) == .success,
                   let text = result as? String { return .found(text, sentence(item, text, deadline)) }
            }
        }
        guard let first = candidates.first, CFEqual(node, focused),
              ["AXStaticText", "AXTextArea", "AXWebArea"].contains(attribute(first, kAXRoleAttribute) as? String ?? "")
        else { return .blocked }
        return .unsupported
    }

    private func sentence(_ item: AXUIElement, _ selected: String, _ deadline: ContinuousClock.Instant) -> String? {
        guard ContinuousClock.now < deadline, CaptureSelectedText.validate(selected) != nil else { return nil }
        let role = attribute(item, kAXRoleAttribute) as? String
        var range = CFRange()
        if let value = attribute(item, kAXSelectedTextRangeAttribute), CFGetTypeID(value) == AXValueGetTypeID(),
           AXValueGetValue(value as! AXValue, .cfRange, &range), range.location >= 0, range.length > 0 {
            let count = attribute(item, kAXNumberOfCharactersAttribute) as? Int
            let selection = NSRange(location: range.location, length: range.length)
            let context = SelectionWindow.sentence(for: selected, range: selection, count: count) { window in
                var bounds = CFRange(location: window.location, length: window.length)
                var result: CFTypeRef?
                guard ContinuousClock.now < deadline, let parameter = AXValueCreate(.cfRange, &bounds),
                      AXUIElementCopyParameterizedAttributeValue(item, kAXStringForRangeParameterizedAttribute as CFString,
                                                                 parameter, &result) == .success else { return nil }
                return result as? String
            }
            if let context { return context }
        }
        guard role == "AXStaticText", let fragment = attribute(item, kAXValueAttribute) as? String else { return nil }
        return SentenceContext.extract(selected, from: fragment)
    }
}
