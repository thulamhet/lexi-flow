import Foundation

struct LookupInput: Codable, Hashable, Sendable {
    let selectedText: String
    let context: String?
    var nativeLanguage = "Vietnamese"
    var targetLanguage = "English"
    var objective = "IELTS Band 7"
    var dictionaryHints: [String]? = nil
}

struct Explanation: Codable, Sendable {
    let lemma, partOfSpeech, meaningVI, definitionEN, phonetic, cefrEstimate: String
    let collocations, synonyms, topics: [String]
    let example, exampleTranslation: String

    func validated() throws -> Self {
        let lists = [collocations, synonyms, topics]
        let fields = [lemma, partOfSpeech, meaningVI, definitionEN, phonetic, example, exampleTranslation] + lists.flatMap { $0 }
        guard example.lowercased() != exampleTranslation.lowercased() else { throw LookupFailure.invalid }
        guard ["A1","A2","B1","B2","C1","C2"].contains(cefrEstimate),
              lists.allSatisfy({ (1...6).contains($0.count) }),
              fields.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 500 })
        else { throw LookupFailure.invalid }
        return self
    }
}

enum LookupFailure: Error { case invalid, unavailable, missingModel, timeout, empty }

typealias MeaningPreview = @Sendable (String) async -> Void

protocol VocabularyProvider: Sendable {
    var id: String { get }
    var promptVersion: Int { get }
    func models() async throws -> [String]
    func explain(_ input: LookupInput, model: String, preview: MeaningPreview) async throws -> Explanation
}

struct DictionaryEntry: Codable, Sendable, Hashable {
    let lemma, part, ipa: String
    let meanings: [String]
    let definitions: [String]

    var hint: String {
        "\(lemma) (\(part)): " + meanings.joined(separator: " / ")
    }

    func card(_ meaning: String) -> Explanation {
        Explanation(lemma: lemma, partOfSpeech: part, meaningVI: meaning,
                    definitionEN: definitions.joined(separator: " · "), phonetic: ipa,
                    cefrEstimate: "", collocations: [], synonyms: [], topics: [], example: "", exampleTranslation: "")
    }
}

protocol DictionaryLookup: Sendable {
    func entries(for text: String) async throws -> [DictionaryEntry]
}

extension Explanation {
    func grounded(in entries: [DictionaryEntry]) -> Explanation {
        guard entries.count == 1, let entry = entries.first, entry.meanings.count == 1,
              let meaning = entry.meanings.first else { return self }
        return Explanation(lemma: entry.lemma, partOfSpeech: entry.part, meaningVI: meaning,
                           definitionEN: definitionEN, phonetic: entry.ipa.isEmpty ? phonetic : entry.ipa,
                           cefrEstimate: cefrEstimate, collocations: collocations, synonyms: synonyms,
                           topics: topics, example: example, exampleTranslation: exampleTranslation)
    }
}
