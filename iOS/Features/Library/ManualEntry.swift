import Foundation

extension LibraryViewModel {
    func saveManual(lemma: String, part: String, meaning: String, sentence: String) async throws {
        let word = lemma.trimmingCharacters(in: .whitespacesAndNewlines)
        let gloss = meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        let source = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        let entry = DictionaryEntry(lemma: word, part: part.trimmingCharacters(in: .whitespacesAndNewlines),
                                    ipa: "", meanings: [gloss], definitions: [])
        try await saveDictionary(entry, meaning: gloss, selection: CapturedText(
            text: word, source: "LexiFlow iPhone", method: .manual, sentence: source.isEmpty ? nil : source))
    }
}
