import SwiftUI

@main struct MobileApp: App {
    @State private var observer = LibraryObserver(library: LibraryViewModel(repository: LocalVocabulary()), cloud: CloudSyncStatus())
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                List(observer.library.items) { Text($0.entry.lemma) }
                    .navigationTitle("LexiFlow")
            }
            .task {
                await observer.library.refresh()
            }
            .onChange(of: phase) {
                if phase == .active { Task { await observer.library.refreshAfterImport() } }
            }
        }
    }
}
