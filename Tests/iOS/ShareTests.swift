import Foundation
import Testing
@testable import LexiFlowiOS

@MainActor @Test func sharedMeaningImportsOnceAndIsolatesBrokenFiles() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let inbox = folder.appendingPathComponent("inbox")
    let text = SharedLookup.term("  “jellyfish!”\n")
    #expect(text == "jellyfish")
    let entries = try await SQLiteDictionary().entries(for: text)
    let entry = try #require(entries.first)
    let meaning = try #require(entry.meanings.first)
    try SharedLookup(text: text, entry: entry, meaning: meaning).enqueue(in: inbox)
    let invalid = inbox.appendingPathComponent("broken.json")
    try Data().write(to: invalid)
    let model = LibraryViewModel(repository: LocalVocabulary(url: folder.appendingPathComponent("Phone.store")))
    await model.refresh()
    let importer = ShareImporter()
    await importer.drain(into: model, from: inbox)
    #expect(model.failure != nil)
    #expect(try FileManager.default.contentsOfDirectory(atPath: inbox.path) == ["broken.json"])
    try FileManager.default.removeItem(at: invalid)
    await importer.drain(into: model, from: inbox)
    #expect(model.items.count == 1)
    #expect(model.items.first?.explanation.meaningVI == meaning)
    #expect(model.items.first?.contexts.count == 1)
    #expect(model.items.first?.contexts.first?.application == "LexiFlow Share")
}
