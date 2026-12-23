import Foundation

struct SaveVocabulary: Sendable {
    let repository: any VocabularyRepository

    func callAsFunction(_ explanation: Explanation, selection: CapturedText) async throws {
        try await repository.save(explanation.validated(), selection: selection)
    }

    func saveDictionary(_ entry: DictionaryEntry, meaning: String, selection: CapturedText) async throws {
        guard entry.meanings.contains(meaning), !meaning.isEmpty else { throw LookupFailure.invalid }
        try await repository.save(entry.card(meaning), selection: selection)
    }

    static func key(_ value: String) -> String {
        value.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: " .,!？!?"))
    }
}
