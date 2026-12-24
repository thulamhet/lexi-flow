import SwiftUI

@main struct LexiFlowiOSApp: App {
    @State private var importer = ShareImporter()
    @State private var tab = MobileTab.home
    @State private var observer: LibraryObserver?
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Group {
                if NSClassFromString("XCTestCase") != nil {
                    Color.clear
                } else if let observer {
                    MainTabs(model: observer.library, cloud: observer.cloud, tab: $tab)
                        .task {
                            await observer.library.refresh()
                            await importer.drain(into: observer.library)
                        }
                } else {
                    OnboardingView(start: start)
                    .onAppear {
                        if UserDefaults.standard.object(forKey: LibrarySync.preference) != nil {
                            start(UserDefaults.standard.bool(forKey: LibrarySync.preference))
                        }
                    }
                }
            }
            .onOpenURL { url in
                if url.scheme == "lexiflow", url.host == "review" { tab = .review }
            }
            .tint(AppColors.accent)
            .onChange(of: phase) {
                if phase == .active, let observer {
                    Task {
                        await observer.library.refreshAfterImport()
                        await importer.drain(into: observer.library)
                    }
                }
            }
        }
    }

    private func start(_ sync: Bool) {
        UserDefaults.standard.set(sync, forKey: LibrarySync.preference)
        observer = LibraryObserver(library: LibraryViewModel(repository: LocalVocabulary()), cloud: CloudSyncStatus())
    }
}
