import Foundation
import SwiftData

@Model final class EntryRecord {
    var id = UUID()
    var lemma = ""
    var key = ""
    var favorite = false
    var created = Date()
    var updated = Date()

    init(_ lemma: String) {
        self.lemma = lemma
        key = SaveVocabulary.key(lemma)
    }
}

@Model final class SenseRecord {
    var id = UUID()
    var entryID = UUID()
    var part = ""
    var meaning = ""
    var payload = Data()
    var updated = Date()

    init(_ value: Explanation, entryID: UUID, payload: Data) {
        self.entryID = entryID
        part = SaveVocabulary.key(value.partOfSpeech)
        meaning = SaveVocabulary.key(value.meaningVI)
        self.payload = payload
    }
}

@Model final class ContextRecord {
    var id = UUID()
    var senseID = UUID()
    var text = ""
    var sentence: String?
    var application = ""
    var capturedAt = Date()

    init(_ selection: CapturedText, senseID: UUID) {
        self.senseID = senseID
        text = selection.text
        sentence = selection.sentence
        application = selection.source
        capturedAt = selection.capturedAt
    }
}

actor LocalVocabulary: VocabularyRepository {
    private let url: URL?
    private var container: ModelContainer?

    init(url: URL? = nil) { self.url = url }

    private func context() throws -> ModelContext {
        if let container { return ModelContext(container) }
        let config = url.map { ModelConfiguration(url: $0, cloudKitDatabase: .none) }
            ?? ModelConfiguration("LexiFlow", cloudKitDatabase: .none)
        let store = try ModelContainer(for: EntryRecord.self, SenseRecord.self, ContextRecord.self, configurations: config)
        container = store
        return ModelContext(store)
    }

    func save(_ explanation: Explanation, selection: CapturedText) throws {
        let db = try context()
        let key = SaveVocabulary.key(explanation.lemma)
        let entry = try db.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.key == key })).first
            ?? EntryRecord(explanation.lemma)
        if entry.modelContext == nil { db.insert(entry) }
        let entryID = entry.id
        let part = SaveVocabulary.key(explanation.partOfSpeech)
        let meaning = SaveVocabulary.key(explanation.meaningVI)
        let existing = try db.fetch(FetchDescriptor<SenseRecord>(predicate: #Predicate {
            $0.entryID == entryID && $0.part == part && $0.meaning == meaning
        })).first
        let sense = try existing ?? SenseRecord(explanation, entryID: entryID, payload: JSONEncoder().encode(explanation))
        if existing == nil { db.insert(sense) }
        let senseID = sense.id
        let sources = try db.fetch(FetchDescriptor<ContextRecord>(predicate: #Predicate { $0.senseID == senseID }))
        if existing != nil, !explanation.example.isEmpty,
           try JSONDecoder().decode(Explanation.self, from: sense.payload).example.isEmpty {
            sense.payload = try JSONEncoder().encode(explanation)
        }
        guard !sources.contains(where: {
            $0.application == selection.source && $0.sentence == selection.sentence &&
            SaveVocabulary.key($0.text) == SaveVocabulary.key(selection.text)
        }) else { try db.save(); return }
        db.insert(ContextRecord(selection, senseID: senseID))
        entry.updated = Date()
        sense.updated = entry.updated
        try db.save()
    }

    func all() throws -> [VocabularySense] {
        let db = try context()
        let entries = Dictionary(grouping: try db.fetch(FetchDescriptor<EntryRecord>()), by: \.id)
        let contexts = Dictionary(grouping: try db.fetch(FetchDescriptor<ContextRecord>(
            sortBy: [SortDescriptor(\.capturedAt, order: .reverse)])), by: \.senseID)
        return try db.fetch(FetchDescriptor<SenseRecord>(sortBy: [SortDescriptor(\.updated, order: .reverse)])).compactMap { row in
            guard let entry = entries[row.entryID]?.first else { return nil }
            let sources = contexts[row.id, default: []].map {
                SourceContext(id: $0.id, selectedText: $0.text, application: $0.application,
                              sentence: $0.sentence, capturedAt: $0.capturedAt)
            }
            return VocabularySense(id: row.id, entry: VocabularyEntry(id: entry.id, lemma: entry.lemma,
                favorite: entry.favorite, created: entry.created, updated: entry.updated),
                explanation: try JSONDecoder().decode(Explanation.self, from: row.payload), contexts: sources)
        }
    }

    func setFavorite(_ favorite: Bool, entryID: UUID) throws {
        let db = try context()
        for row in try db.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.id == entryID })) {
            row.favorite = favorite
            row.updated = Date()
        }
        try db.save()
    }

    func delete(senseID: UUID) throws {
        let db = try context()
        guard let row = try db.fetch(FetchDescriptor<SenseRecord>(predicate: #Predicate { $0.id == senseID })).first else { return }
        let entryID = row.entryID
        for source in try db.fetch(FetchDescriptor<ContextRecord>(predicate: #Predicate { $0.senseID == senseID })) {
            db.delete(source)
        }
        if try db.fetchCount(FetchDescriptor<SenseRecord>(predicate: #Predicate { $0.entryID == entryID })) == 1 {
            for entry in try db.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.id == entryID })) {
                db.delete(entry)
            }
        }
        db.delete(row)
        try db.save()
    }
}
