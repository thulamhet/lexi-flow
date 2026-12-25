import Foundation
import Testing
#if os(iOS)
@testable import LexiFlowiOS
#else
@testable import LexiFlow
#endif

private let bank = DictionaryEntry(lemma: "bank", part: "noun", ipa: "/bæŋk/", meanings: ["bờ", "ngân hàng"], definitions: [])

@Test func editValidatesOfflineFieldsAndPreservesMetadata() throws {
    let original = bank.card("bờ")
    var edit = SenseEdit(original)
    edit.meaning = " ... "
    #expect(throws: SenseEditError.emptyMeaning) { try edit.applying(to: original) }
    edit.meaning = "  bờ sông "
    edit.translation = "Chúng tôi đi dọc bờ sông."
    #expect(throws: SenseEditError.orphanTranslation) { try edit.applying(to: original) }
    edit.example = "We walked along the river bank."
    edit.topics = "Nature, Environment, nature, "
    let value = try edit.applying(to: original)
    #expect(value.meaningVI == "bờ sông")
    #expect(value.topics == ["Nature", "Environment"])
    #expect(value.phonetic == original.phonetic)
    #expect(value.exampleTranslation == edit.translation)
}

@Test func editingKeepsSourcesAndScheduleAndProtectsManualCorrections() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("Library.store")
    let repo = LocalVocabulary(url: url)
    let source = CapturedText(text: "bank", source: "Test", method: .accessibility, sentence: "We sat on the bank.")
    for meaning in bank.meanings { try await repo.save(bank.card(meaning), selection: source) }
    let original = try #require(try await repo.all().first { $0.explanation.meaningVI == "bờ" })
    let state = try await repo.submit(senseID: original.id, expectedCount: 0, rating: .good, at: Date())
    var edit = SenseEdit(original.explanation)
    edit.meaning = "NGÂN HÀNG."
    await #expect(throws: SenseEditError.duplicate) { try await repo.edit(senseID: original.id, changes: edit) }
    edit.meaning = "bờ sông"
    edit.definition = "Edge of a river"
    try await repo.edit(senseID: original.id, changes: edit)
    edit.example = "A river bank."
    edit.definition = "Automatic definition"
    try await repo.save(edit.applying(to: original.explanation), selection: source)
    let reopened = LocalVocabulary(url: url)
    let items = try await reopened.all()
    #expect(items.count == 2)
    let saved = try #require(items.first { $0.id == original.id })
    #expect(saved.explanation.meaningVI == "bờ sông")
    #expect(saved.explanation.definitionEN == "Edge of a river")
    #expect(saved.contexts.map(\.id) == original.contexts.map(\.id))
    #expect(saved.review == state)
    #expect(try await reopened.history(senseID: original.id).count == 1)
}

@Test func collocationsCanBeEditedSearchedAndCleared() throws {
    var draft = SenseEdit(bank.card("bờ"))
    draft.phrases = "  river   bank\nRiver bank\n\n steep bank "
    let value = try draft.applying(to: bank.card("bờ"))
    #expect(value.collocations == ["river bank", "steep bank"])
    let entry = VocabularyEntry(id: UUID(), lemma: "bank", favorite: false, created: .now, updated: .now)
    let card = VocabularySense(id: UUID(), entry: entry, explanation: value, contexts: [])
    #expect(card.matches("steep"))
    draft = SenseEdit(value)
    draft.phrases = ""
    #expect(try draft.applying(to: value).collocations.isEmpty)
}
