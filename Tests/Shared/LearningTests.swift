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
