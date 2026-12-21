import SwiftUI

@Observable @MainActor final class AppCoordinator {
    var enabled = UserDefaults.standard.object(forKey: "automatic") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled, forKey: "automatic") }
    }
}
