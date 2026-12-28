import Foundation
import SwiftData

actor ExtensionVocabulary {
    static let shared = ExtensionVocabulary()
    private var active: (sync: Bool, store: ModelContainer)?

    func save(_ items: [SharedLookup]) throws {
        guard !items.isEmpty, items.allSatisfy({ !$0.meaning.isEmpty && $0.entry.meanings.contains($0.meaning) })
        else { throw LookupFailure.invalid }
        do {
            let db = try ModelContext(container())
            db.autosaveEnabled = false
            for item in items {
                let selection = CapturedText(text: item.text, source: "LexiFlow Share", method: .manual)
                try VocabularyStore.insert(item.entry.card(item.meaning), selection: selection, into: db)
                db.processPendingChanges()
            }
            try db.save()
        } catch {
            try SharedLookup.enqueue(items)
        }
    }

    func save(_ explanation: Explanation, selection: CapturedText) throws {
        let value = try explanation.validated()
        do {
            let db = try ModelContext(container())
            db.autosaveEnabled = false
            try VocabularyStore.insert(value, selection: selection, into: db)
            try db.save()
        } catch {
            try SharedExplanation(text: selection.text, value: value).enqueue()
        }
    }

    private func container() throws -> ModelContainer {
        guard let root = VocabularyStore.groupRoot else { throw LookupFailure.unavailable }
        let marker = root.appendingPathComponent("LibraryStore.json")
        let sync = try JSONDecoder().decode(Bool.self, from: Data(contentsOf: marker))
        let configuration = VocabularyStore.configuration(sync: sync)
        guard configuration.url.resolvingSymlinksInPath().path.hasPrefix(root.resolvingSymlinksInPath().path + "/"),
              FileManager.default.fileExists(atPath: configuration.url.path) else { throw LookupFailure.unavailable }
        if let active, active.sync == sync { return active.store }
        active = nil
        let store = try VocabularyStore.open(configuration)
        active = (sync, store)
        return store
    }
}
