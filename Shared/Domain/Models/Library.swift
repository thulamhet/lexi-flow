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
        let values = [entry.lemma, explanation.meaningVI, explanation.definitionEN] + explanation.topics + explanation.collocations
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
