import SwiftUI

@main struct LexiFlowApp: App {
    @NSApplicationDelegateAdaptor(LexiFlowDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra("LexiFlow", systemImage: "book.closed") {
            MenuBarView(model: delegate.coordinator)
        }
    }
}

@MainActor final class LexiFlowDelegate: NSObject, NSApplicationDelegate {
    let coordinator = AppContainer.makeCoordinator()

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        coordinator.openLibrary(.overview)
        return false
    }
}

@MainActor enum AppContainer {
    static func makeCoordinator() -> AppCoordinator {
        let cache = MemoryCache()
        let lookup = LookupVocabulary(provider: Ollama(), cache: cache)
        let apple = LookupVocabulary(provider: AppleVocabulary(), cache: cache)
        return AppCoordinator(capture: CaptureSelectedText(service: AccessibilityTextCapture(primaryHeight: CGDisplayBounds(CGMainDisplayID()).height)),
                              lookup: LookupViewModel(dictionary: SQLiteDictionary(), lookup: lookup, apple: apple, appleName: AppleVocabulary.name,
                                                      availability: { AppleVocabulary.availability }),
                              library: LibraryViewModel(repository: LocalVocabulary()))
    }
}
