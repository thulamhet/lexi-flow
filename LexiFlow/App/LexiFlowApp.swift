import SwiftUI

@main struct LexiFlowApp: App {
    @State private var coordinator = AppContainer.makeCoordinator()

    var body: some Scene {
        MenuBarExtra("LexiFlow", systemImage: "book.closed") {
            MenuBarView(model: coordinator)
        }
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
