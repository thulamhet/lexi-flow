import Testing
@testable import LexiFlow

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
