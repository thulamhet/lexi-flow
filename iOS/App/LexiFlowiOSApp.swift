import AppIntents
import SwiftUI

@main struct LexiFlowiOSApp: App {
    @State private var shortcut = ClipboardLookup.shared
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
                        .sheet(item: $shortcut.selection) { selection in
                            LookupView(model: observer.library, copiedText: selection.text)
                                .id(selection.id)
                        }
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

@MainActor @Observable private final class ClipboardLookup {
    static let shared = ClipboardLookup()

    struct Selection: Identifiable {
        let id = UUID()
        let text: String
    }

    var selection: Selection?

    func open() {
        let text = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let quote = text.components(separatedBy: .newlines).first ?? ""
        if quote.hasPrefix("“"), quote.hasSuffix("”"), quote.count >= 2 {
            selection = Selection(text: String(quote.dropFirst().dropLast()))
        } else {
            selection = Selection(text: text)
        }
    }
}

struct LookupClipboardIntent: AppIntent {
    static let title: LocalizedStringResource = "Tra từ đã sao chép"
    static let description = IntentDescription("Mở LexiFlow và tra từ hoặc cụm từ tiếng Anh trong bảng nhớ tạm.")
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult {
        ClipboardLookup.shared.open()
        return .result()
    }
}

struct LexiFlowShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LookupClipboardIntent(),
                    phrases: ["Tra từ đã sao chép bằng \(.applicationName)"],
                    shortTitle: "Tra từ đã sao chép", systemImageName: "doc.on.clipboard")
    }
}
