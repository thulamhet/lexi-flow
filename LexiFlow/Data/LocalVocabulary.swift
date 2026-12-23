import Foundation
import SwiftData
import Security

enum LibrarySync {
    static let identifier = "iCloud.com.nguyencongthu.lexiflow"
    static let preference = "syncLibraryWithCloudKit"
    static let available: Bool = {
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        func values(_ key: String) -> [String] {
            SecTaskCopyValueForEntitlement(task, key as CFString, nil) as? [String] ?? []
        }
        return values("com.apple.developer.icloud-container-identifiers").contains(identifier)
            && values("com.apple.developer.icloud-services").contains("CloudKit")
    }()
    static let enabled = available && UserDefaults.standard.bool(forKey: preference)
}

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
    var manuallyEdited: Bool?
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

@Model final class ReviewRecord {
    var id = UUID()
    var senseID = UUID()
    var date = Date()
    var rating = 0
    var elapsedDays = 0
    var scheduledDays = 0.0

    func event() throws -> ReviewEvent {
        guard let grade = ReviewRating(rawValue: rating) else { throw ReviewError.corrupt }
        return ReviewEvent(id: id, senseID: senseID, date: date, rating: grade,
                           elapsedDays: elapsedDays, scheduledDays: scheduledDays)
    }

    init(_ state: ReviewState, previous: ReviewState?, rating: ReviewRating) {
        senseID = state.senseID
        date = state.lastReview
        self.rating = rating.rawValue
        elapsedDays = Int(date.timeIntervalSince(previous?.lastReview ?? date) / 86400)
        scheduledDays = state.due.timeIntervalSince(date) / 86400
    }
}

@Model final class ProgressRecord {
    var senseID = UUID()
    var payload = Data()

    init(_ id: UUID) { senseID = id }

    func decode() throws -> ReviewState {
        try JSONDecoder().decode(ReviewState.self, from: payload)
    }
}

actor LocalVocabulary: VocabularyRepository, ReviewRepository {
    nonisolated let scheduler: any ReviewScheduler = SwiftFSRSScheduler()

    static func makeContainer(configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(for: EntryRecord.self, SenseRecord.self, ContextRecord.self,
                           ReviewRecord.self, ProgressRecord.self, configurations: configuration)
    }

    private let url: URL?
    private var container: ModelContainer?

    private let replayReviews: Bool

    init(url: URL? = nil, replayReviews: Bool = false) {
        self.url = url
        if url == nil {
            let defaults = UserDefaults.standard
            if LibrarySync.enabled { defaults.set(true, forKey: "libraryHasCloudHistory") }
            self.replayReviews = defaults.bool(forKey: "libraryHasCloudHistory")
        } else {
            self.replayReviews = replayReviews
        }
    }

    private func context() throws -> ModelContext {
        if let container { return ModelContext(container) }
        let config = url.map { ModelConfiguration(url: $0, cloudKitDatabase: .none) }
            ?? ModelConfiguration("LexiFlow", cloudKitDatabase: LibrarySync.enabled ? .private(LibrarySync.identifier) : .none)
        let store = try Self.makeContainer(configuration: config)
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
        if existing != nil, sense.manuallyEdited != true, !explanation.example.isEmpty,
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

    func edit(senseID: UUID, changes: SenseEdit) throws {
        let db = try context()
        guard let sense = try db.fetch(FetchDescriptor<SenseRecord>(predicate: #Predicate { $0.id == senseID })).first
        else { throw SenseEditError.missing }
        let original = try JSONDecoder().decode(Explanation.self, from: sense.payload)
        let value = try changes.applying(to: original)
        let entryID = sense.entryID
        let part = sense.part
        let meaning = SaveVocabulary.key(value.meaningVI)
        let conflicts = FetchDescriptor<SenseRecord>(predicate: #Predicate {
            $0.entryID == entryID && $0.part == part && $0.meaning == meaning && $0.id != senseID
        })
        guard try db.fetchCount(conflicts) == 0 else { throw SenseEditError.duplicate }
        sense.payload = try JSONEncoder().encode(value)
        sense.meaning = meaning
        sense.manuallyEdited = true
        sense.updated = Date()
        let entry = try db.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.id == entryID })).first
        entry?.updated = sense.updated
        try db.save()
    }

    func saved(lemmas: [String]) throws -> [SavedMeaning] {
        let keys = Array(Set(lemmas.map(SaveVocabulary.key))).filter { !$0.isEmpty }
        guard !keys.isEmpty else { return [] }
        let db = try context()
        let entries = try db.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { keys.contains($0.key) }))
        guard !entries.isEmpty else { return [] }
        let ids = entries.map(\.id)
        let rows = try db.fetch(FetchDescriptor<SenseRecord>(predicate: #Predicate { ids.contains($0.entryID) },
            sortBy: [SortDescriptor(\.updated, order: .reverse)]))
        let senseIDs = rows.map(\.id)
        let progress = try schedules(db, ids: senseIDs)
        return try rows.map { row in
            let value = try JSONDecoder().decode(Explanation.self, from: row.payload)
            return SavedMeaning(id: row.id, lemma: value.lemma, meaning: value.meaningVI,
                                review: progress[row.id])
        }
    }

    private func schedules(_ db: ModelContext, ids: [UUID]? = nil) throws -> [UUID: ReviewState] {
        if !replayReviews {
            var snapshots = FetchDescriptor<ProgressRecord>()
            if let ids { snapshots.predicate = #Predicate { ids.contains($0.senseID) } }
            var results = [UUID: ReviewState]()
            for row in try db.fetch(snapshots) { results[row.senseID] = try row.decode() }
            return results
        }
        var request = FetchDescriptor<ReviewRecord>()
        if let ids { request.predicate = #Predicate { ids.contains($0.senseID) } }
        let events = try db.fetch(request).map { try $0.event() }
        return try scheduler.reconcile(events)
    }

    func all() throws -> [VocabularySense] {
        let db = try context()
        let progress = try schedules(db)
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
                explanation: try JSONDecoder().decode(Explanation.self, from: row.payload), contexts: sources,
                review: progress[row.id])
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
        try db.delete(model: ReviewRecord.self, where: #Predicate { $0.senseID == senseID })
        try db.delete(model: ProgressRecord.self, where: #Predicate { $0.senseID == senseID })
        db.delete(row)
        try db.save()
    }

    func submit(senseID: UUID, expectedCount: Int, rating: ReviewRating, at date: Date) throws -> ReviewState {
        let db = try context()
        guard try db.fetchCount(FetchDescriptor<SenseRecord>(predicate: #Predicate { $0.id == senseID })) == 1
        else { throw ReviewError.stale }
        let row = try db.fetch(FetchDescriptor<ProgressRecord>(predicate: #Predicate { $0.senseID == senseID })).first
        let previous = try replayReviews ? schedules(db, ids: [senseID])[senseID] : row?.decode()
        guard (previous?.count ?? 0) == expectedCount, previous?.due ?? .distantPast <= date
        else { throw ReviewError.stale }
        let next = try scheduler.schedule(senseID, previous: previous, rating: rating, at: date)
        let progress = row ?? ProgressRecord(senseID)
        progress.payload = try JSONEncoder().encode(next)
        if row == nil { db.insert(progress) }
        db.insert(ReviewRecord(next, previous: previous, rating: rating))
        try db.save()
        return next
    }

    func activity(calendar: Calendar) throws -> StudyActivity {
        let db = try context()
        var senses = FetchDescriptor<SenseRecord>()
        senses.propertiesToFetch = [\.id, \.entryID]
        var parents = [UUID: UUID]()
        for row in try db.fetch(senses) { parents[row.id] = row.entryID }
        var records = FetchDescriptor<ReviewRecord>()
        records.propertiesToFetch = [\.id, \.senseID, \.date]
        var seen = Set<UUID>()
        var activity = StudyActivity(calendar: calendar)
        try db.enumerate(records, batchSize: 500) { row in
            if seen.insert(row.id).inserted, let id = parents[row.senseID] { activity.record(entryID: id, at: row.date) }
        }
        return activity
    }

    func history(senseID: UUID) throws -> [ReviewEvent] {
        let db = try context()
        let request = FetchDescriptor<ReviewRecord>(predicate: #Predicate { $0.senseID == senseID },
                                                    sortBy: [SortDescriptor(\.date, order: .reverse)])
        var seen = Set<UUID>()
        return try db.fetch(request).filter { seen.insert($0.id).inserted }
            .map { try $0.event() }
            .sorted { ($0.date, $0.id.uuidString) > ($1.date, $1.id.uuidString) }
    }
}
