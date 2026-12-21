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
