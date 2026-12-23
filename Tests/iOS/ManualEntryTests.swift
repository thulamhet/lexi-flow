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
