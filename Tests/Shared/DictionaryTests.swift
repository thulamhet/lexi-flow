import Testing
#if os(iOS)
@testable import LexiFlowiOS
#else
@testable import LexiFlow
#endif

@Test func bundledDictionary() async throws {
    let dictionary = SQLiteDictionary()
    let result = try await dictionary.entries(for: "JELLYFISH")
    #expect(result.first?.meanings == ["sứa"])
    #expect(try await dictionary.entries(for: "jellyfishes") == result)
    #expect(try await dictionary.entries(for: "ran").contains { $0.lemma == "run" })
    #expect(try await dictionary.entries(for: "take   into account").first?.part == "verb")
    #expect(try await dictionary.entries(for: "bank").flatMap(\.meanings).contains("ngân hàng"))
    #expect(try await dictionary.entries(for: "' OR 1=1 --").isEmpty)
}

@Test func dictionaryCorrectsSingleGlossAndPreservesContextForAmbiguity() async throws {
    let dictionary = SQLiteDictionary()
    let wrong = Explanation(lemma: "jellyfish", partOfSpeech: "noun", meaningVI: "sự sống",
                            definitionEN: "A sea animal", phonetic: "?", cefrEstimate: "B1",
                            collocations: ["jellyfish sting"], synonyms: ["medusa"], topics: ["Nature"],
                            example: "A jellyfish.", exampleTranslation: "Một con sứa.")
    let result = wrong.grounded(in: try await dictionary.entries(for: "jellyfish"))
    #expect(result.meaningVI == "sứa")
    #expect(result.phonetic.contains("dʒ"))
    let banks = try await dictionary.entries(for: "bank")
    let river = try #require(banks.first).card("bờ sông")
    #expect(river.grounded(in: banks).meaningVI == "bờ sông")
}

import Foundation

@Test func offlineSaveThenEnrichWithoutDuplicate() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("dictionary-test.store")
    let repository = LocalVocabulary(url: url)
    let save = SaveVocabulary(repository: repository)
    let entries = try await SQLiteDictionary().entries(for: "jellyfish")
    let entry = try #require(entries.first)
    let selection = CapturedText(text: "jellyfish", source: "fixture", method: .accessibility, sentence: "A jellyfish swam by.")
    try await save.saveDictionary(entry, meaning: "sứa", selection: selection)
    let initial = try await LocalVocabulary(url: url).all()
    #expect(initial.first?.explanation.meaningVI == "sứa")
    #expect(initial.first?.explanation.example.isEmpty == true)
    let enriched = Explanation(lemma: "jellyfish", partOfSpeech: "noun", meaningVI: "sứa",
        definitionEN: "A sea animal", phonetic: entry.ipa, cefrEstimate: "B1",
        collocations: ["jellyfish sting"], synonyms: ["medusa"], topics: ["Nature"],
        example: "A jellyfish swam by.", exampleTranslation: "Một con sứa bơi qua.")
    try await save(enriched, selection: selection)
    try await save.saveDictionary(entry, meaning: "sứa", selection: selection)
    let final = try await LocalVocabulary(url: url).all()
    #expect(final.count == 1)
    #expect(final.first?.id == initial.first?.id)
    #expect(final.first?.contexts.count == 1)
    #expect(final.first?.explanation.example == enriched.example)
}
