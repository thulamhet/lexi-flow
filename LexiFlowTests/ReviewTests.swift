import Foundation
import SwiftData
import Testing
@testable import LexiFlow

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
    #expect(FSRS().reconcile(history)[card.id] == result)
    try await reopened.delete(senseID: card.id)
    #expect(try await reopened.history(senseID: card.id).isEmpty)
    #expect(try await reopened.all().count == 1)
}
