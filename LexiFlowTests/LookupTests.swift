import Foundation
import Testing
@testable import LexiFlow

@Test func excludeRemoteModels() throws {
    let tags = #"{"models":[{"name":"local"},{"name":"x:cloud"},{"name":"alias","remote_model":"x"}]}"#
    #expect(try Ollama.localModels(Data(tags.utf8)) == ["local"])
}

private func decode(_ text: String) throws -> Explanation {
    var stream = OllamaStream()
    _ = try stream.append(chunk(text, done: true))
    return try stream.finish()
}

@Test func rejectMalformedAndEmpty() {
    #expect(throws: LookupFailure.invalid) { try decode("{}") }
    #expect(throws: LookupFailure.empty) { try decode("") }
}

private actor FakeProvider: VocabularyProvider {
    let id = "fake"
    let promptVersion = 1
    var calls = 0
    func models() async throws -> [String] { ["a","b"] }
    func explain(_ input: LookupInput, model: String, preview: MeaningPreview = { _ in }) async throws -> Explanation {
        calls += 1
        return Explanation(lemma:"bank", partOfSpeech:"noun", meaningVI:"bờ", definitionEN:"edge of a river",
                           phonetic:"/bæŋk/", cefrEstimate:"B1", collocations:["river bank"], synonyms:["shore"],
                           topics:["Nature"], example:"We sat on the bank.", exampleTranslation:"Chúng tôi ngồi bên bờ sông.")
    }
}

@Test func cacheSeparatesContextAndModel() async throws {
    let provider = FakeProvider()
    let lookup = LookupVocabulary(provider: provider, cache: MemoryCache())
    let river = LookupInput(selectedText:"bank", context:"river bank")
    for model in ["a","a","b"] { _ = try await lookup(river, model:model) }
    _ = try await lookup(.init(selectedText:"bank", context:"bank loan"), model:"a")
    #expect(await provider.calls == 3)
}

@Test func decodeStructuredExplanationAndRejectBadFields() async throws {
    let entry = try await FakeProvider().explain(.init(selectedText: "bank", context: nil), model: "a")
    let encoded = try JSONEncoder().encode(entry)
    let json = String(decoding: encoded, as: UTF8.self)
    #expect(try decode(json).meaningVI == "bờ")
    #expect(throws: LookupFailure.invalid) {
        try decode(json.replacingOccurrences(of: entry.example, with: entry.exampleTranslation))
    }
    #expect(throws: LookupFailure.invalid) {
        try decode(json.replacingOccurrences(of: "B1", with: "C3"))
    }
    #expect(throws: LookupFailure.invalid) {
        try decode(json.replacingOccurrences(of: "shore", with: "  "))
    }
}

private actor SuspendedProvider: VocabularyProvider {
    let id = "delayed"
    let promptVersion = 1
    var started = false
    func models() async throws -> [String] { ["a"] }
    func explain(_ input: LookupInput, model: String, preview: MeaningPreview = { _ in }) async throws -> Explanation {
        started = true
        // Simulate a provider that returns data even after cancellation.
        try? await Task.sleep(for: .seconds(2))
        return try await FakeProvider().explain(input, model: model)
    }
}

@Test func cancelledInferenceCannotPopulateCache() async throws {
    let cache = MemoryCache()
    let provider = SuspendedProvider()
    let lookup = LookupVocabulary(provider: provider, cache: cache)
    let input = LookupInput(selectedText: "bank", context: nil)
    let task = Task { try await lookup(input, model: "a") }
    while await !provider.started { await Task.yield() }
    task.cancel()
    await #expect(throws: CancellationError.self) { try await task.value }
    let key = LookupKey(provider: provider.id, model: "a", version: 1, input: input)
    #expect(await cache.get(key) == nil)
}

private func chunk(_ text: String, done: Bool = false) throws -> String {
    let data = try JSONSerialization.data(withJSONObject: ["message": ["content": text], "done": done])
    return String(decoding: data, as: UTF8.self)
}

@Test func previewOnlyAfterCompleteEscapedMeaning() throws {
    var stream = OllamaStream()
    #expect(try stream.append(chunk(#"{"meaningVI":"bờ,"#)) == nil)
    #expect(try stream.append(chunk(#" \"bờ sông\"""#)) == nil)
    #expect(try stream.append(chunk(#","lemma":"bank","#)) == "bờ, \"bờ sông\"")
    #expect(try stream.append(chunk(#""partOfSpeech":"noun","#)) == nil)
    #expect(throws: LookupFailure.invalid) { try stream.finish() }
    #expect(throws: LookupFailure.invalid) { try stream.append(#"{"error":"offline"}"#) }
}

@Test func schemaStartsWithMeaningAndKeepsContextAsData() throws {
    let input = LookupInput(selectedText: "bank", context: #"A bank. "}, "stream": false, "model":"other""#)
    let body = try Ollama.chatBody(input, model: "local")
    let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
    #expect(json["stream"] as? Bool == true)
    #expect(json["model"] as? String == "local")
    let messages = try #require(json["messages"] as? [[String: String]])
    let user = try #require(messages.last?["content"])
    let quoted = try JSONDecoder().decode([String: String].self, from: Data(user.utf8))
    #expect(quoted["context"] == input.context)
    #expect(quoted["selectedText"] == input.selectedText)
    #expect(String(decoding: body, as: UTF8.self).contains(#""properties":{"meaningVI":"#))
}

@Test func cacheIsolatesProvidersWithSameModelName() async throws {
    let cache = MemoryCache()
    let provider = FakeProvider()
    let input = LookupInput(selectedText: "bank", context: "The river bank")
    let lookup = LookupVocabulary(provider: provider, cache: cache)
    _ = try await lookup(input, model: "local")
    let otherKey = LookupKey(provider: AppleVocabulary().id, model: "local", version: 1, input: input)
    #expect(await cache.get(otherKey) == nil)
}

@Test func appleRefusesUnrecognizedModel() async {
    await #expect(throws: LookupFailure.unavailable) {
        try await AppleVocabulary().explain(.init(selectedText: "bank", context: nil), model: "unsupported", preview: { _ in })
    }
}
