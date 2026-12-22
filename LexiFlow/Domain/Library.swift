import Foundation

struct VocabularyEntry: Identifiable, Sendable {
    let id: UUID
    let lemma: String
    let favorite: Bool
    let created, updated: Date
}

struct SourceContext: Identifiable, Sendable {
    let id: UUID
    let selectedText, application: String
    let sentence: String?
    let capturedAt: Date
}

struct VocabularySense: Identifiable, Sendable {
    let id: UUID
    let entry: VocabularyEntry
    let explanation: Explanation
    let contexts: [SourceContext]
    var review: ReviewState? = nil

    func matches(_ term: String) -> Bool {
        let values = [entry.lemma, explanation.meaningVI, explanation.definitionEN] + explanation.topics
        return term.isEmpty || values.contains { $0.localizedStandardContains(term) }
            || contexts.contains { $0.selectedText.localizedStandardContains(term) }
    }
}

struct SavedMeaning: Identifiable, Sendable {
    let id: UUID
    let lemma: String
    let meaning: String
    let review: ReviewState?
}

protocol VocabularyRepository: Sendable {
    func save(_ explanation: Explanation, selection: CapturedText) async throws
    func edit(senseID: UUID, changes: SenseEdit) async throws
    func saved(lemmas: [String]) async throws -> [SavedMeaning]
    func all() async throws -> [VocabularySense]
    func setFavorite(_ favorite: Bool, entryID: UUID) async throws
    func delete(senseID: UUID) async throws
}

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
