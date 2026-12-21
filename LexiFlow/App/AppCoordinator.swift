import SwiftUI

@Observable @MainActor final class AppCoordinator {
    var trusted = AccessibilityPermission.granted
    func refresh() { trusted = AccessibilityPermission.granted }
    func request() { AccessibilityPermission.request() }
    var enabled = UserDefaults.standard.object(forKey: "automatic") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled, forKey: "automatic") }
    }
}
