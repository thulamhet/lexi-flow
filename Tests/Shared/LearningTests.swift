import Foundation
import Testing
#if os(iOS)
@testable import LexiFlowiOS
#else
@testable import LexiFlow
#endif

@Test func mistakesConvergeResolveAndReopen() throws {
    let id = UUID()
    let first = UUID()
    func event(_ n: Int, _ correct: Bool, _ session: UUID = UUID()) -> LearningAttempt {
        LearningAttempt(senseID: id, date: Date(timeIntervalSince1970: Double(n)), kind: .quiz,
                        correct: correct, session: session)
    }
    let wrong = event(0, false)
    let events = [wrong, wrong, event(1, true, first), event(2, true, first), event(3, true)]
    let partial = try #require(LearningHistory(events.reversed()).mistakes.first)
    #expect(partial.count == 1 && partial.streak == 2)
    let fixed = events + [event(4, true)]
    #expect(LearningHistory(fixed).mistakes.first?.resolved == true)
    let again = try #require(LearningHistory(fixed + [event(5, false)]).mistakes.first)
    #expect(again.count == 2 && again.streak == 0)
}

@Test func practicePersistsAndClozeRatingCountsOnlyOnce() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("Test.store")
    let repo = LocalVocabulary(url: url)
    let word = DictionaryEntry(lemma: "rain", part: "noun", ipa: "", meanings: ["mưa"], definitions: [])
    try await repo.save(word.card("mưa"), selection: CapturedText(text: "rain", source: "test", method: .manual))
    let cards = try await repo.all()
    let id = try #require(cards.first?.id)
    let answer = LearningAttempt(senseID: id, kind: .cloze, correct: false, response: "ran", expected: "rain")
    try await repo.record(answer)
    #expect(try await repo.history(senseID: id).isEmpty)
    _ = try await repo.submit(senseID: id, expectedCount: 0, rating: .again, at: .now, linkedAttempt: answer.id)
    let reopened = LocalVocabulary(url: url, replayReviews: true)
    let history = try await reopened.learningHistory()
    #expect(history.mistakes.first?.count == 1)
    #expect(history.mistakes.first?.last.response == "ran")
    try await reopened.delete(senseID: id)
    #expect(try await reopened.learningHistory().attempts.isEmpty)
}

@Test func dailyPlanAdaptsAndResetsWithoutLosingMistakes() {
    let date = Date(timeIntervalSince1970: 1700000000)
    let tomorrow = date.addingTimeInterval(86400)
    let cards = (0..<4).map { i in
        let word = DictionaryEntry(lemma: "term \(i)", part: "", ipa: "", meanings: ["nghĩa \(i)"], definitions: [])
        return VocabularySense(id: UUID(), entry: VocabularyEntry(id: UUID(), lemma: word.lemma,
            favorite: false, created: date, updated: date), explanation: word.card(word.meanings[0]), contexts: [])
    }
    let bad = LearningAttempt(senseID: cards[0].id, date: date, kind: .quiz, correct: false)
    let typed = LearningAttempt(senseID: cards[1].id, date: date, kind: .writing, correct: true)
    let retried = LearningAttempt(senseID: cards[0].id, date: date.addingTimeInterval(1), kind: .retry, correct: true, session: UUID())
    func plan(_ items: [VocabularySense], _ date: Date, _ events: [LearningAttempt]) -> DailyLearningPlan {
        DailyLearningPlan(items: items, activity: nil, history: LearningHistory(events), now: date,
                          newTarget: 10, quizTarget: 10, writingTarget: 5, retryTarget: 3)
    }
    #expect(plan([], date, []).missions.isEmpty)
    #expect(plan([cards[0]], date, []).missions.map(\.id) == [.fresh, .writing])
    let today = plan(cards, date, [bad, typed, typed, retried])
    #expect(today.missions.map(\.target) == [4, 4, 4, 1])
    #expect(today.missions.map(\.done) == [0, 1, 1, 1])
    #expect(today.writing.count == 3 && today.retry.isEmpty)
    let next = plan(cards, tomorrow, [bad, typed, retried])
    #expect(next.missions.allSatisfy { $0.done == 0 })
    #expect(next.retry.first?.id == cards[0].id)
}

@Test func dailyReviewProgressTracksPreviouslyLearnedCardsOnly() {
    let now = Date(timeIntervalSince1970: 1700000000)
    let yesterday = now.addingTimeInterval(-86400)
    let word = DictionaryEntry(lemma: "rain", part: "noun", ipa: "", meanings: ["mưa"], definitions: [])
    let entry = VocabularyEntry(id: UUID(), lemma: "rain", favorite: false, created: yesterday, updated: now)
    var card = VocabularySense(id: UUID(), entry: entry, explanation: word.card("mưa"), contexts: [])
    var activity = StudyActivity()
    func plan() -> DailyLearningPlan {
        DailyLearningPlan(items: [card], activity: activity, history: LearningHistory(), now: now,
                          newTarget: 10, quizTarget: 0, writingTarget: 0, retryTarget: 0)
    }
    #expect(DailyGoal(target: 10, learned: 0, items: [card]).target == 1)
    #expect(plan().next?.id == .fresh)
    activity.record(entryID: entry.id, at: yesterday)
    card.review = ReviewState(senseID: card.id, lastReview: yesterday, due: now, stability: 1,
                              difficulty: 6, phase: .review, count: 1)
    #expect(plan().next?.id == .review)
    #expect(DailyGoal(target: 10, learned: 0, items: [card]).fraction == 0)
    activity.record(entryID: entry.id, at: now)
    card.review = ReviewState(senseID: card.id, lastReview: now, due: now.addingTimeInterval(600),
                              stability: 2, difficulty: 5, phase: .review, count: 2)
    #expect(plan().next == nil)
    #expect(plan().missions.first?.done == 1)
}

@Test func correctSpellingDoesNotHideAnExplicitForgottenRating() {
    let id = UUID()
    let answer = LearningAttempt(senseID: id, kind: .cloze, correct: true)
    let grade = LearningAttempt(senseID: id, kind: .flash, correct: false, linkedAttempt: answer.id)
    let history = LearningHistory([grade, answer, grade])
    #expect(history.mistakes.first?.count == 1)
    #expect(history.mistakes.first?.last.kind == .flash)
}

@Test func historyCombinesConfusionsAndLimitsWeeklyCounts() {
    let date = Date(timeIntervalSince1970: 1700000000)
    let first = LearningAttempt(senseID: UUID(), date: date, kind: .quiz, correct: false,
                                response: "weather", expected: "whether")
    let second = LearningAttempt(senseID: UUID(), date: date.addingTimeInterval(-8 * 86400), kind: .quiz,
                                 correct: false, response: "whether", expected: "weather")
    let history = LearningHistory([first, second, first])
    #expect(history.recentErrorCount(at: date) == 1)
    #expect(history.confusions.first?.count == 2)
}
