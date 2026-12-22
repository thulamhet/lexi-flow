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
