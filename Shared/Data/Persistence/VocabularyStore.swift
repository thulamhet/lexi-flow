import Foundation
import SwiftData

enum VocabularyStore {
    static func open(_ configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(for: EntryRecord.self, SenseRecord.self, ContextRecord.self,
                           ReviewRecord.self, ProgressRecord.self, PracticeRecord.self, configurations: configuration)
    }

    #if os(iOS)
    static var groupRoot: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: ReviewSnapshot.group)
    }

    static func configuration(sync: Bool) -> ModelConfiguration {
        ModelConfiguration("LexiFlow", groupContainer: .identifier(ReviewSnapshot.group),
                           cloudKitDatabase: sync ? .private(LibrarySync.identifier) : .none)
    }

    static func publish(_ current: ModelConfiguration, sync: Bool) {
        guard let root = groupRoot else { return }
        let marker = root.appendingPathComponent("LibraryStore.json")
        guard current.url.resolvingSymlinksInPath() == configuration(sync: sync).url.resolvingSymlinksInPath() else {
            try? FileManager.default.removeItem(at: marker)
            return
        }
        UserDefaults(suiteName: ReviewSnapshot.group)?.set(UserDefaults.standard.bool(forKey: "libraryHasCloudHistory"), forKey: "replayWidgetReviews")
        try? JSONEncoder().encode(sync).write(to: marker, options: .atomic)
    }
    #endif

    static func insert(_ explanation: Explanation, selection: CapturedText, into db: ModelContext) throws {
        let key = SaveVocabulary.key(explanation.lemma)
        let entries = try db.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.key == key }))
        let entry = entries.min { $0.id.uuidString < $1.id.uuidString } ?? EntryRecord(explanation.lemma)
        if entry.modelContext == nil { db.insert(entry) }
        let entryID = entry.id
        let part = SaveVocabulary.key(explanation.partOfSpeech)
        let meaning = SaveVocabulary.key(explanation.meaningVI)
        let entryIDs = entries.map(\.id)
        let matches = try db.fetch(FetchDescriptor<SenseRecord>(predicate: #Predicate {
            entryIDs.contains($0.entryID) && $0.part == part && $0.meaning == meaning
        }))
        let existing = matches.min { $0.id.uuidString < $1.id.uuidString }
        let sense = try existing ?? SenseRecord(explanation, entryID: entryID, payload: JSONEncoder().encode(explanation))
        if existing == nil { db.insert(sense) }
        let senseID = sense.id
        let senseIDs = matches.map(\.id)
        let sources = try db.fetch(FetchDescriptor<ContextRecord>(predicate: #Predicate { senseIDs.contains($0.senseID) }))
        if existing != nil, !matches.contains(where: { $0.manuallyEdited == true }), !explanation.example.isEmpty,
           try JSONDecoder().decode(Explanation.self, from: sense.payload).example.isEmpty {
            sense.payload = try JSONEncoder().encode(explanation)
        }
        guard !sources.contains(where: {
            $0.application == selection.source && $0.sentence == selection.sentence &&
            SaveVocabulary.key($0.text) == SaveVocabulary.key(selection.text)
        }) else { return }
        db.insert(ContextRecord(selection, senseID: senseID))
        entry.updated = Date()
        sense.updated = entry.updated
    }
}
