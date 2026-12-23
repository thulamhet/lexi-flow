import Foundation
import Testing
#if os(iOS)
@testable import LexiFlowiOS
#else
@testable import LexiFlow
#endif

@Test func dailyGoalCountsOnlyFirstStudyOfEachWordAcrossSenses() {
    var activity = StudyActivity()
    let now = Date()
    let yesterday = activity.calendar.date(byAdding: .day, value: -1, to: now)!
    let bank = UUID()
    activity.record(entryID: bank, at: now)
    activity.record(entryID: bank, at: yesterday)
    activity.record(entryID: bank, at: now)
    activity.record(entryID: UUID(), at: now)
    #expect(activity.counts(on: yesterday) == .init(newWords: 1, reviews: 1))
    #expect(activity.counts(on: now) == .init(newWords: 1, reviews: 3))
}

@Test func dailyGoalAllowsExtraWordsWithoutOverfilling() {
    #expect(DailyGoal(target: 0, learned: 0).target == 10)
    #expect(DailyGoal(target: 10, learned: 7).remaining == 3)
    let complete = DailyGoal(target: 5, learned: 8)
    #expect(complete.learned == 8)
    #expect(complete.remaining == 0)
    #expect(complete.fraction == 1)
}

@Test func streakSurvivesUntilMidnightThenResetsAfterAMissedDay() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 12)))
    func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: start)! }
    var activity = StudyActivity(calendar: calendar)
    #expect(activity.streak(asOf: start) == .init())
    let id = UUID()
    for offset in [0, 1, 1, 2, 5] { activity.record(entryID: id, at: day(offset)) }
    #expect(activity.streak(asOf: day(2)) == .init(current: 3, longest: 3))
    #expect(activity.streak(asOf: day(3)) == .init(current: 3, longest: 3))
    #expect(activity.streak(asOf: day(4)) == .init(current: 0, longest: 3))
    #expect(activity.streak(asOf: day(5)) == .init(current: 1, longest: 3))
    #expect(activity.counts(on: day(2)).newWords == 0)
}

@Test func vietnameseMidnightStartsANewStudyDay() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "Asia/Ho_Chi_Minh"))
    let midnight = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
    var activity = StudyActivity(calendar: calendar)
    activity.record(entryID: UUID(), at: midnight.addingTimeInterval(-1))
    #expect(activity.counts(on: midnight).reviews == 0)
    activity.record(entryID: UUID(), at: midnight)
    #expect(activity.streak(asOf: midnight).current == 2)
}

@Test func activityRebuildsFromPersistedEventsAndSurvivesRestart() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("Daily.store")
    let repo = LocalVocabulary(url: url)
    let word = DictionaryEntry(lemma: "bank", part: "noun", ipa: "", meanings: ["bờ", "ngân hàng"], definitions: [])
    for meaning in word.meanings {
        try await repo.save(word.card(meaning), selection: CapturedText(text: "bank", source: "test", method: .accessibility))
    }
    let calendar = Calendar.current
    let today = Date()
    let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: today))
    let items = try await repo.all()
    let first = try #require(items.first)
    let second = try #require(items.last)
    let empty = try await repo.activity(calendar: calendar)
    #expect(empty.counts(on: today) == .init())
    _ = try await repo.submit(senseID: first.id, expectedCount: 0, rating: .good, at: yesterday)
    _ = try await repo.submit(senseID: second.id, expectedCount: 0, rating: .again, at: today)
    let reopened = LocalVocabulary(url: url)
    let history = try await reopened.activity(calendar: calendar)
    #expect(history.counts(on: yesterday) == .init(newWords: 1, reviews: 1))
    #expect(history.counts(on: today) == .init(newWords: 0, reviews: 1))
    #expect(history.streak(asOf: today).current == 2)
    try await reopened.delete(senseID: first.id)
    let remaining = try await reopened.activity(calendar: calendar)
    #expect(remaining.streak(asOf: today).current == 1)
    #expect(remaining.counts(on: today).newWords == 1)
}

@MainActor @Test func activityOnlyUpdatesAfterSuccessfulRatings() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let model = LibraryViewModel(repository: LocalVocabulary(url: folder.appendingPathComponent("Daily.store")))
    await model.refresh()
    let word = DictionaryEntry(lemma: "bank", part: "noun", ipa: "", meanings: ["bờ", "ngân hàng"], definitions: [])
    for meaning in word.meanings {
        try await model.saveDictionary(word, meaning: meaning, selection: CapturedText(text: "bank", source: "test", method: .accessibility))
    }
    #expect(model.activity?.counts(on: Date()).newWords == 0)
    let first = try #require(model.items.first)
    let second = try #require(model.items.last)
    try await model.rate(first, .again)
    #expect(model.activity?.counts(on: Date()) == .init(newWords: 1, reviews: 1))
    do {
        try await model.rate(first, .good)
        Issue.record("Stale rating accepted")
    } catch ReviewError.stale {}
    try await model.rate(second, .easy)
    #expect(model.activity?.counts(on: Date()) == .init(newWords: 1, reviews: 2))
    await model.delete(first)
    #expect(model.activity?.counts(on: Date()) == .init(newWords: 1, reviews: 1))
}
