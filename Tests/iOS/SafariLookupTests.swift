import Foundation
import Testing
@testable import LexiFlowiOS

@Test func safariOnlyQueuesAnExplicitDictionaryChoice() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let dictionary = SQLiteDictionary()
    let raw = Data(#"{"action":"lookup","text":" “jellyfish!” "}"#.utf8)
    let request = try JSONDecoder().decode(SafariLookup.self, from: raw)
    let matches = try await request.run(dictionary: dictionary, inbox: folder)
    let entry = try #require(matches.first)
    let index = try #require(entry.meanings.firstIndex { $0.contains("sứa") })
    #expect(!FileManager.default.fileExists(atPath: folder.path))
    let save = SafariLookup(action: .save, text: request.text, entryIndex: 0, meaningIndex: index)
    _ = try await save.run(dictionary: dictionary, inbox: folder)
    let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
    #expect(files.count == 1)
    let file = try #require(files.first)
    let queued = try JSONDecoder().decode(SharedLookup.self, from: Data(contentsOf: file))
    #expect(queued.meaning == entry.meanings[index])
    #expect(queued.text == "jellyfish")
}

@Test func safariRejectsInvalidSelectionsAndIndices() async {
    for request in [SafariLookup(action: .lookup, text: String(repeating: "a", count: 151)),
                    SafariLookup(action: .lookup, text: "  "),
                    SafariLookup(action: .save, text: "bank", entryIndex: -1, meaningIndex: 0),
                    SafariLookup(action: .save, text: "bank", entryIndex: 0, meaningIndex: 999)] {
        await #expect(throws: LookupFailure.self) {
            try await request.run(dictionary: SQLiteDictionary(), inbox: nil)
        }
    }
}
