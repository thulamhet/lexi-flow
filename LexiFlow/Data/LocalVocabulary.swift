import Foundation
import SwiftData
import Security

enum LibrarySync {
    static let identifier = "iCloud.com.nguyencongthu.lexiflow"
    static let preference = "syncLibraryWithCloudKit"
    static let available: Bool = {
        #if os(iOS)
        return true
        #else
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        func values(_ key: String) -> [String] {
            SecTaskCopyValueForEntitlement(task, key as CFString, nil) as? [String] ?? []
        }
        return values("com.apple.developer.icloud-container-identifiers").contains(identifier)
            && values("com.apple.developer.icloud-services").contains("CloudKit")
        #endif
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

    func event(as idOverride: UUID) throws -> ReviewEvent {
        guard let grade = ReviewRating(rawValue: rating) else { throw ReviewError.corrupt }
        return ReviewEvent(id: id, senseID: idOverride, date: date, rating: grade,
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

private struct LibraryGroups {
    struct Key: Hashable {
        let entry: UUID
        let part: String
        let meaning: String
    }

    let entries: [UUID: VocabularyEntry]
    let groups: [[SenseRecord]]
    let canonical: [UUID: UUID]

    init(_ db: ModelContext, keys: [String]? = nil) throws {
        var request = FetchDescriptor<EntryRecord>()
        if let keys { request.predicate = #Predicate { keys.contains($0.key) } }
        let records = try db.fetch(request)
        var entries = [UUID: VocabularyEntry]()
        for group in Dictionary(grouping: records, by: \.key).values {
            guard let first = group.min(by: { $0.id.uuidString < $1.id.uuidString }) else { continue }
            let entry = VocabularyEntry(id: first.id, lemma: first.lemma,
                favorite: group.contains(where: \.favorite),
                created: group.map(\.created).min() ?? first.created,
                updated: group.map(\.updated).max() ?? first.updated)
            for row in group { entries[row.id] = entry }
        }
        self.entries = entries
        var senses = FetchDescriptor<SenseRecord>()
        if keys != nil {
            let ids = records.map(\.id)
            senses.predicate = #Predicate { ids.contains($0.entryID) }
        }
        let rows = try db.fetch(senses).filter { entries[$0.entryID] != nil }
        let grouped = Dictionary(grouping: rows) {
            Key(entry: entries[$0.entryID]?.id ?? $0.entryID, part: $0.part, meaning: $0.meaning)
        }
        var canonical = [UUID: UUID]()
        groups = grouped.values.map { group in
            let sorted = group.sorted { $0.id.uuidString < $1.id.uuidString }
            for row in sorted { canonical[row.id] = sorted[0].id }
            return sorted
        }
        self.canonical = canonical
    }

    func explanation(_ group: [SenseRecord]) throws -> Explanation {
        let preferred = group.sorted {
            if ($0.manuallyEdited == true) != ($1.manuallyEdited == true) { return $0.manuallyEdited == true }
            return $0.updated > $1.updated
        }
        guard let first = preferred.first else { throw SenseEditError.missing }
        let value = try JSONDecoder().decode(Explanation.self, from: first.payload)
        if first.manuallyEdited != true, value.example.isEmpty {
            for row in preferred.dropFirst() {
                let other = try JSONDecoder().decode(Explanation.self, from: row.payload)
                if !other.example.isEmpty { return other }
            }
        }
        return value
    }

    func members(_ id: UUID) -> [SenseRecord] {
        groups.first { $0.first?.id == canonical[id] } ?? []
    }
}

private struct ContextKey: Hashable {
    let text: String
    let sentence: String?
    let application: String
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
        let index = try LibraryGroups(db)
        let members = index.members(senseID)
        let value = try changes.applying(to: index.explanation(members))
        let meaning = SaveVocabulary.key(value.meaningVI)
        let parent = index.entries[sense.entryID]?.id
        guard !index.groups.contains(where: { group in
            guard let row = group.first, row.id != index.canonical[senseID] else { return false }
            return index.entries[row.entryID]?.id == parent && row.part == sense.part && row.meaning == meaning
        }) else { throw SenseEditError.duplicate }
        let updated = Date()
        let payload = try JSONEncoder().encode(value)
        for member in members {
            member.payload = payload
            member.meaning = meaning
            member.manuallyEdited = true
            member.updated = updated
        }
        let ids = members.map(\.entryID)
        for entry in try db.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { ids.contains($0.id) })) {
            entry.updated = updated
        }
        try db.save()
    }

    func saved(lemmas: [String]) throws -> [SavedMeaning] {
        let keys = Array(Set(lemmas.map(SaveVocabulary.key))).filter { !$0.isEmpty }
        guard !keys.isEmpty else { return [] }
        return try library(keys: keys).map {
            SavedMeaning(id: $0.id, lemma: $0.explanation.lemma, meaning: $0.explanation.meaningVI,
                         review: $0.review)
        }
    }

    private func schedules(_ db: ModelContext, aliases: [UUID: UUID], filtered: Bool) throws -> [UUID: ReviewState] {
        let ids = Array(aliases.keys)
        if !replayReviews {
            var snapshots = FetchDescriptor<ProgressRecord>()
            if filtered { snapshots.predicate = #Predicate { ids.contains($0.senseID) } }
            var results = [UUID: ReviewState]()
            for row in try db.fetch(snapshots) { results[row.senseID] = try row.decode() }
            return results
        }
        var request = FetchDescriptor<ReviewRecord>()
        if filtered { request.predicate = #Predicate { ids.contains($0.senseID) } }
        let events = try db.fetch(request).compactMap { row -> ReviewEvent? in
            guard let id = aliases[row.senseID] else { return nil }
            return try row.event(as: id)
        }
        return try scheduler.reconcile(events)
    }

    func all() throws -> [VocabularySense] {
        try library(keys: nil)
    }

    private func library(keys: [String]?) throws -> [VocabularySense] {
        let db = try context()
        let index = try LibraryGroups(db, keys: keys)
        guard !index.groups.isEmpty else { return [] }
        let progress = try schedules(db, aliases: index.canonical, filtered: keys != nil)
        let records = keys == nil ? try db.fetch(FetchDescriptor<ContextRecord>(
            sortBy: [SortDescriptor(\.capturedAt, order: .reverse)])) : []
        let contexts = Dictionary(grouping: records) { index.canonical[$0.senseID] ?? $0.senseID }
        var result = [(Date, VocabularySense)]()
        for group in index.groups {
            guard let first = group.first, let entry = index.entries[first.entryID] else { continue }
            let explanation = try index.explanation(group)
            var seen = Set<ContextKey>()
            let sources = contexts[first.id, default: []].compactMap { row -> SourceContext? in
                let key = ContextKey(text: SaveVocabulary.key(row.text), sentence: row.sentence, application: row.application)
                guard seen.insert(key).inserted else { return nil }
                return SourceContext(id: row.id, selectedText: row.text, application: row.application,
                                     sentence: row.sentence, capturedAt: row.capturedAt)
            }
            let item = VocabularySense(id: first.id, entry: entry, explanation: explanation,
                                       contexts: sources, review: progress[first.id])
            result.append((group.map(\.updated).max() ?? first.updated, item))
        }
        return result.sorted { ($0.0, $0.1.id.uuidString) > ($1.0, $1.1.id.uuidString) }.map(\.1)
    }

    func setFavorite(_ favorite: Bool, entryID: UUID) throws {
        let db = try context()
        guard let entry = try db.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.id == entryID })).first else { return }
        let key = entry.key
        for row in try db.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.key == key })) {
            row.favorite = favorite
            row.updated = Date()
        }
        try db.save()
    }

    func delete(senseID: UUID) throws {
        let db = try context()
        let rows = try LibraryGroups(db).members(senseID)
        guard !rows.isEmpty else { return }
        let ids = rows.map(\.id)
        let parents = Set(rows.map(\.entryID))
        for source in try db.fetch(FetchDescriptor<ContextRecord>(predicate: #Predicate { ids.contains($0.senseID) })) {
            db.delete(source)
        }
        for id in parents {
            let siblings = try db.fetch(FetchDescriptor<SenseRecord>(predicate: #Predicate { $0.entryID == id }))
            if siblings.allSatisfy({ ids.contains($0.id) }) {
                for entry in try db.fetch(FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.id == id })) {
                    db.delete(entry)
                }
            }
        }
        for row in try db.fetch(FetchDescriptor<ReviewRecord>(predicate: #Predicate { ids.contains($0.senseID) })) {
            db.delete(row)
        }
        for row in try db.fetch(FetchDescriptor<ProgressRecord>(predicate: #Predicate { ids.contains($0.senseID) })) {
            db.delete(row)
        }
        for row in rows { db.delete(row) }
        try db.save()
    }

    func submit(senseID: UUID, expectedCount: Int, rating: ReviewRating, at date: Date) throws -> ReviewState {
        let db = try context()
        guard try db.fetchCount(FetchDescriptor<SenseRecord>(predicate: #Predicate { $0.id == senseID })) == 1
        else { throw ReviewError.stale }
        let row = try db.fetch(FetchDescriptor<ProgressRecord>(predicate: #Predicate { $0.senseID == senseID })).first
        let previous: ReviewState?
        if replayReviews {
            let index = try LibraryGroups(db)
            guard index.canonical[senseID] == senseID else { throw ReviewError.stale }
            let aliases = index.canonical.filter { $0.value == senseID }
            previous = try schedules(db, aliases: aliases, filtered: true)[senseID]
        } else {
            previous = try row?.decode()
        }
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
        let index = try LibraryGroups(db)
        var parents = [UUID: UUID]()
        for group in index.groups {
            for row in group { parents[row.id] = index.entries[row.entryID]?.id }
        }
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
        let ids = try LibraryGroups(db).members(senseID).map(\.id)
        guard !ids.isEmpty else { return [] }
        let request = FetchDescriptor<ReviewRecord>(predicate: #Predicate { ids.contains($0.senseID) },
                                                    sortBy: [SortDescriptor(\.date, order: .reverse)])
        var seen = Set<UUID>()
        return try db.fetch(request).filter { seen.insert($0.id).inserted }
            .map { try $0.event(as: senseID) }
            .sorted { ($0.date, $0.id.uuidString) > ($1.date, $1.id.uuidString) }
    }
}
