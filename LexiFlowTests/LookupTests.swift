import Foundation
import Testing
@testable import LexiFlow

@Test func excludeRemoteModels() throws {
    let tags = #"{"models":[{"name":"local"},{"name":"x:cloud"},{"name":"alias","remote_model":"x"}]}"#
    #expect(try Ollama.localModels(Data(tags.utf8)) == ["local"])
}

@Test func rejectMalformedAndEmpty() {
    #expect(throws: LookupFailure.invalid) { try Ollama.decode(Data("{}".utf8)) }
    #expect(throws: LookupFailure.empty) { try Ollama.decode(Data(#"{"message":{"content":""}}"#.utf8)) }
}

private actor FakeProvider: VocabularyProvider {
    let id = "fake"
    let promptVersion = 1
    var calls = 0
    func models() async throws -> [String] { ["a","b"] }
    func explain(_ input: LookupInput, model: String) async throws -> Explanation {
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
