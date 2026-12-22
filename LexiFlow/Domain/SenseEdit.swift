import Foundation

enum SenseEditError: Error {
    case emptyMeaning, orphanTranslation, duplicate, missing
}

struct SenseEdit: Sendable, Equatable {
    var meaning: String
    var definition: String
    var example: String
    var translation: String
    var topics: String

    init(_ original: Explanation) {
        meaning = original.meaningVI
        definition = original.definitionEN
        example = original.example
        translation = original.exampleTranslation
        topics = original.topics.joined(separator: ", ")
    }

    func applying(to original: Explanation) throws -> Explanation {
        let gloss = meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !SaveVocabulary.key(gloss).isEmpty else { throw SenseEditError.emptyMeaning }
        let sentence = example.trimmingCharacters(in: .whitespacesAndNewlines)
        let translated = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sentence.isEmpty || translated.isEmpty else { throw SenseEditError.orphanTranslation }
        var seen = Set<String>()
        let tags = topics.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
        return Explanation(lemma: original.lemma, partOfSpeech: original.partOfSpeech, meaningVI: gloss,
            definitionEN: definition.trimmingCharacters(in: .whitespacesAndNewlines),
            phonetic: original.phonetic, cefrEstimate: original.cefrEstimate,
            collocations: original.collocations, synonyms: original.synonyms,
            topics: topics == original.topics.joined(separator: ", ") ? original.topics : tags,
            example: sentence, exampleTranslation: translated)
    }
}
