import Foundation

struct LookupKey: Hashable, Sendable {
    let provider: String
    let model: String
    let version: Int
    let input: LookupInput
}

protocol VocabularyCache: Sendable {
    func get(_ key: LookupKey) async -> Explanation?
    func put(_ value: Explanation, for key: LookupKey) async
}

struct LookupVocabulary: Sendable {
    let provider: any VocabularyProvider
    let cache: any VocabularyCache

    func callAsFunction(_ input: LookupInput, model: String, preview: MeaningPreview = { _ in }) async throws -> Explanation {
        try Task.checkCancellation()
        let key = LookupKey(provider: provider.id, model: model, version: provider.promptVersion, input: input)
        if let value = await cache.get(key) { return value }
        let value = try await provider.explain(input, model: model, preview: preview).validated()
        try Task.checkCancellation()
        await cache.put(value, for: key)
        return value
    }
}
