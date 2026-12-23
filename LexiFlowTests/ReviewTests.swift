import Foundation
import SwiftData
import Testing
#if os(iOS)
@testable import LexiFlowiOS
#else
@testable import LexiFlow
#endif

private func seedOldStore(_ url: URL) throws {
    let store = try ModelContainer(for: EntryRecord.self, SenseRecord.self, ContextRecord.self,
                                   configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
    let db = ModelContext(store)
    let entry = EntryRecord("bank")
    db.insert(entry)
    let word = DictionaryEntry(lemma: "bank", part: "noun", ipa: "", meanings: ["bờ", "ngân hàng"], definitions: [])
    for meaning in word.meanings {
        let value = word.card(meaning)
        db.insert(SenseRecord(value, entryID: entry.id, payload: try JSONEncoder().encode(value)))
    }
    try db.save()
}

@Test func migrateAndScheduleEachSenseIndependently() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("Old.store")
    try seedOldStore(url)
    let repo = LocalVocabulary(url: url)
    let now = Date(timeIntervalSince1970: 100000)
    let items = try await repo.all()
    #expect(GetDueReviews(items, at: now).fresh.count == 2)
    let card = try #require(items.first)
    let submit = SubmitReview(repository: repo)
    async let attempt1 = try? submit(card, rating: .good, at: now)
    async let attempt2 = try? submit(card, rating: .good, at: now)
    let saved = await [attempt1, attempt2].compactMap { $0 }
    #expect(saved.count == 1)
    let next = try #require(saved.first)
    let reopened = LocalVocabulary(url: url)
    let loaded = try await reopened.all()
    let early = GetDueReviews(loaded, at: now)
    #expect(early.due.isEmpty)
    #expect(early.fresh.count == 1)
    #expect(early.next == now.addingTimeInterval(600))
    let current = try #require(GetDueReviews(loaded, at: next.due).due.first)
    #expect(current.review == next)
    let rate = SubmitReview(repository: reopened)
    await #expect(throws: ReviewError.stale) { try await rate(current, rating: .easy, at: now) }
    let result = try await rate(current, rating: .good, at: next.due)
    let history = try await reopened.history(senseID: card.id)
    #expect(history.count == 2)
    #expect(history.first?.scheduledDays == 2)
    #expect(try SwiftFSRSScheduler().reconcile(history)[card.id] == result)
    try await reopened.delete(senseID: card.id)
    #expect(try await reopened.history(senseID: card.id).isEmpty)
    #expect(try await reopened.all().count == 1)
}

@MainActor @Test func ratingMovesCardOutOfQueueWithoutLosingOtherMeanings() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("Library.store")
    try seedOldStore(url)
    let model = LibraryViewModel(repository: LocalVocabulary(url: url))
    await model.refresh()
    let card = try #require(model.items.first)
    try await model.rate(card, .again)
    let queue = GetDueReviews(model.items, at: Date())
    #expect(queue.fresh.count == 1)
    #expect(queue.due.isEmpty)
    let next = try #require(queue.next)
    let history = try await model.history(card.id)
    #expect(history.first?.date.addingTimeInterval(60) == next)
    #expect(GetDueReviews(model.items, at: next).due.first?.id == card.id)
    await model.refresh()
    #expect(model.items.first?.review?.due == next)
}

@Test func importedConcurrentRatingsOverrideStaleSnapshots() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("Imported.store")
    try seedOldStore(url)
    let store = try LocalVocabulary.makeContainer(configuration: ModelConfiguration(url: url, cloudKitDatabase: .none))
    let db = ModelContext(store)
    let id = try #require(db.fetch(FetchDescriptor<SenseRecord>()).first?.id)
    let now = Date(timeIntervalSince1970: 100000)
    let scheduler = SwiftFSRSScheduler()
    for rating in [ReviewRating.good, .again] {
        let state = try scheduler.schedule(id, previous: nil, rating: rating, at: now)
        let snapshot = ProgressRecord(id)
        snapshot.payload = try JSONEncoder().encode(state)
        db.insert(snapshot)
        let event = ReviewRecord(state, previous: nil, rating: rating)
        db.insert(event)
        let copy = ReviewRecord(state, previous: nil, rating: rating)
        copy.id = event.id
        db.insert(copy)
    }
    try db.save()
    let repo = LocalVocabulary(url: url, replayReviews: true)
    let events = try await repo.history(senseID: id)
    #expect(events.count == 2)
    let expected = try #require(scheduler.reconcile(events)[id])
    #expect(expected.count == 2)
    #expect(try await repo.all().first { $0.id == id }?.review == expected)
    #expect(try await repo.saved(lemmas: ["bank"]).first { $0.id == id }?.review == expected)
    #expect(try await repo.activity(calendar: .current).counts(on: now).reviews == 2)
    await #expect(throws: ReviewError.stale) {
        try await repo.submit(senseID: id, expectedCount: 1, rating: .good, at: expected.due)
    }
    let next = try await repo.submit(senseID: id, expectedCount: 2, rating: .good, at: expected.due)
    #expect(next.count == 3)
    let reopened = LocalVocabulary(url: url, replayReviews: true)
    #expect(try await reopened.all().first { $0.id == id }?.review == next)
}

@MainActor @Test func importRefreshReplacesCachedActivityAndLibrary() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("ImportRefresh.store")
    try seedOldStore(url)
    let model = LibraryViewModel(repository: LocalVocabulary(url: url, replayReviews: true))
    await model.refresh()
    let card = try #require(model.items.first)
    let now = Date()
    #expect(model.activity?.counts(on: now).reviews == 0)
    let writer = LocalVocabulary(url: url)
    let next = try await writer.submit(senseID: card.id, expectedCount: 0, rating: .good, at: now)
    await model.refreshAfterImport()
    #expect(model.items.first { $0.id == card.id }?.review == next)
    #expect(model.activity?.counts(on: now).reviews == 1)
    try await writer.delete(senseID: card.id)
    await model.refreshAfterImport()
    #expect(model.items.count == 1)
    #expect(model.activity?.counts(on: now).reviews == 0)
}
