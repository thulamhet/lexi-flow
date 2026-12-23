import SwiftUI
import CoreData
import CloudKit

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
        guard LibrarySync.available, NSClassFromString("XCTestCase") == nil else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(accountChanged),
            name: .CKAccountChanged, object: nil)
        guard LibrarySync.enabled else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(cloudEvent),
            name: NSPersistentCloudKitContainer.eventChangedNotification, object: nil)
        Task { await coordinator.library.refresh() }
    }

    @objc nonisolated private func accountChanged(_ notification: Notification) {
        Task { @MainActor in await coordinator.cloud.accountChanged() }
    }

    @objc nonisolated private func cloudEvent(_ notification: Notification) {
        guard let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                as? NSPersistentCloudKitContainer.Event else { return }
        let operation = CloudSyncStatus.Operation(event.type)
        let id = event.identifier
        let end = event.endDate
        let failure = event.succeeded ? nil : event.error?.localizedDescription ?? "Hãy kiểm tra kết nối iCloud."
        Task { @MainActor in
            coordinator.cloud.update(operation, id: id, end: end, failure: failure)
            if operation == .download, end != nil, failure == nil {
                await coordinator.library.refreshAfterImport()
            }
        }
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
