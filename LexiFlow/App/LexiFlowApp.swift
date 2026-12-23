import SwiftUI
import CoreData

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

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard LibrarySync.enabled, NSClassFromString("XCTestCase") == nil else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(cloudEvent),
            name: NSPersistentCloudKitContainer.eventChangedNotification, object: nil)
        Task { await coordinator.library.refresh() }
    }

    @objc nonisolated private func cloudEvent(_ notification: Notification) {
        guard let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                as? NSPersistentCloudKitContainer.Event,
              event.type == .import, event.endDate != nil, event.succeeded else { return }
        Task { @MainActor in await coordinator.library.refreshAfterImport() }
    }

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
