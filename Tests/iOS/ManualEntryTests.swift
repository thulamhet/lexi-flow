import Foundation
import Testing
@testable import LexiFlowiOS

@MainActor @Test func manualEntryPreservesMeaningAndOptionalSource() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let model = LibraryViewModel(repository: LocalVocabulary(url: folder.appendingPathComponent("Phone.store")))
    await model.refresh()
    for sentence in [" ", " The bank approved her loan. "] {
        try await model.saveManual(lemma: " bank ", part: " noun ", meaning: " ngân hàng ", sentence: sentence)
    }
    #expect(model.items.count == 1)
    let card = try #require(model.items.first)
    #expect(card.entry.lemma == "bank")
    #expect(card.explanation.meaningVI == "ngân hàng")
    #expect(card.explanation.partOfSpeech == "noun")
    #expect(card.contexts.count == 2)
    #expect(card.contexts.compactMap(\.sentence) == ["The bank approved her loan."])
    #expect(card.contexts.allSatisfy { $0.application == "LexiFlow iPhone" })
}

@MainActor @Test func phoneClozeAndRatingPersistAcrossRelaunch() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("Review.store")
    let model = LibraryViewModel(repository: LocalVocabulary(url: url, replayReviews: true))
    await model.refresh()
    try await model.saveManual(lemma: "bank", part: "noun", meaning: "ngân hàng",
                               sentence: "The bank approved her loan.")
    let card = try #require(GetDueReviews(model.items, at: Date()).fresh.first)
    let exercise = try #require(ClozeExercise(contexts: card.contexts))
    #expect(exercise.prompt == "The ______ approved her loan.")
    #expect(exercise.matches("Bank"))
    #expect(try await model.history(card.id).isEmpty)
    try await model.rate(card, .good)
    let reopened = LibraryViewModel(repository: LocalVocabulary(url: url, replayReviews: true))
    await reopened.refresh()
    let review = try #require(reopened.items.first?.review)
    let queue = GetDueReviews(reopened.items, at: review.lastReview)
    #expect(queue.due.isEmpty && queue.fresh.isEmpty)
    #expect(queue.next == review.due)
    #expect(GetDueReviews(reopened.items, at: review.due).due.first?.id == card.id)
    #expect(reopened.activity?.counts(on: review.lastReview) == .init(newWords: 1, reviews: 1))
    #expect(reopened.activity?.streak(asOf: review.lastReview).current == 1)
}
