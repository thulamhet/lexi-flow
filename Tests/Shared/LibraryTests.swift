import Foundation
import Testing
#if os(iOS)
@testable import LexiFlowiOS
#else
@testable import LexiFlow
#endif

@Test func normalizeWithoutLosingVietnameseTones() {
    #expect(SaveVocabulary.key("  Take   into ACCOUNT. ") == "take into account")
    #expect(SaveVocabulary.key("bờ") != SaveVocabulary.key("bơ"))
}

@Test func diskRoundTripAndIndependentSenses() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("Test.store")
    let save = SaveVocabulary(repository: LocalVocabulary(url: url))
    func add(_ meaning: String, _ sentence: String) async throws {
        let value = Explanation(lemma: "bank", partOfSpeech: "noun", meaningVI: meaning, definitionEN: "bank",
            phonetic: "/bæŋk/", cefrEstimate: "B1", collocations: ["river bank"], synonyms: ["shore"],
            topics: ["Nature"], example: "A bank", exampleTranslation: "Một bờ sông")
        try await save(value, selection: CapturedText(text: "bank", source: "test", method: .accessibility, sentence: sentence))
    }
    try await add("bờ sông", "River bank")
    try await add("Bờ sông.", "River bank")
    try await add("bờ sông", "On the bank")
    try await add("ngân hàng", "A bank loan")
    let repo = LocalVocabulary(url: url)
    let items = try await repo.all()
    #expect(items.count == 2)
    let river = try #require(items.first { $0.matches("bờ") })
    #expect(river.contexts.count == 2)
    try await repo.setFavorite(true, entryID: river.entry.id)
    try await repo.delete(senseID: river.id)
    let remaining = try await repo.all()
    #expect(remaining.count == 1)
    #expect(remaining.first?.entry.favorite == true)
    #expect(remaining.first?.contexts.first?.sentence == "A bank loan")
}

@MainActor @Test func firstSaveUpdatesAnOpenEmptyLibrary() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let model = LibraryViewModel(repository: LocalVocabulary(url: folder.appendingPathComponent("Test.store")))
    await model.refresh()
    #expect(model.items.isEmpty)
    let value = Explanation(lemma: "charge", partOfSpeech: "verb", meaningVI: "thu phí", definitionEN: "Ask for payment",
        phonetic: "/tʃɑːdʒ/", cefrEstimate: "B1", collocations: ["charge a fee"], synonyms: ["bill"],
        topics: ["Finance"], example: "They charge a fee.", exampleTranslation: "Họ thu phí.")
    try await model.save(value, selection: CapturedText(text: "charged", source: "test", method: .accessibility))
    #expect(model.items.count == 1)
    #expect(model.items.first?.matches("charged") == true)
    #expect(model.items.first?.matches("finance") == true)
}

#if os(macOS)
@Test func savedFormsIncludeEverySenseAndIndependentProgress() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let repo = LocalVocabulary(url: folder.appendingPathComponent("Library.store"))
    let word = DictionaryEntry(lemma: "mitigate", part: "verb", ipa: "", meanings: ["giảm nhẹ", "giảm thiểu"], definitions: [])
    for gloss in word.meanings {
        try await repo.save(word.card(gloss), selection: CapturedText(text: word.lemma, source: "test", method: .accessibility))
    }
    let forms = try await SQLiteDictionary().entries(for: "mitigated").map(\.lemma)
    let first = try #require(try await repo.saved(lemmas: ["MITIGATE"]).first)
    let state = try await repo.submit(senseID: first.id, expectedCount: 0, rating: .good, at: Date())
    let matches = try await repo.saved(lemmas: forms + ["mitigated"])
    #expect(Set(matches.map(\.meaning)) == Set(word.meanings))
    #expect(matches.compactMap(\.review) == [state])
    #expect(try await repo.saved(lemmas: ["mit"]).isEmpty)
}
#endif
