import SwiftUI

@main struct LexiFlowiOSApp: App {
    @State private var observer: LibraryObserver?
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Group {
                if NSClassFromString("XCTestCase") != nil {
                    Color.clear
                } else if let observer {
                    LibraryView(model: observer.library, cloud: observer.cloud)
                        .task { await observer.library.refresh() }
                } else {
                    OnboardingView(start: start)
                    .onAppear {
                        if UserDefaults.standard.object(forKey: LibrarySync.preference) != nil {
                            start(UserDefaults.standard.bool(forKey: LibrarySync.preference))
                        }
                    }
                }
            }
            .tint(Color(red: 0.04, green: 0.48, blue: 0.46))
            .onChange(of: phase) {
                if phase == .active, let observer {
                    Task { await observer.library.refreshAfterImport() }
                }
            }
        }
    }

    private func start(_ sync: Bool) {
        UserDefaults.standard.set(sync, forKey: LibrarySync.preference)
        observer = LibraryObserver(library: LibraryViewModel(repository: LocalVocabulary()), cloud: CloudSyncStatus())
    }
}
