import Foundation

struct SafariLookup: Codable, Sendable {
    enum Action: String, Codable { case lookup, save }
    let action: Action
    let text: String
    var entryIndex: Int?
    var meaningIndex: Int?

    func run(dictionary: SQLiteDictionary, inbox: URL? = SharedLookup.inbox) async throws -> [DictionaryEntry] {
        guard text.utf8.count <= 1024 else { throw LookupFailure.invalid }
        let term = SharedLookup.term(text)
        guard !term.isEmpty, term.count <= 150, !term.contains("\0") else { throw LookupFailure.invalid }
        let entries = try await dictionary.entries(for: term)
        if action == .save {
            guard let entryIndex, entries.indices.contains(entryIndex),
                  let meaningIndex, entries[entryIndex].meanings.indices.contains(meaningIndex)
            else { throw LookupFailure.invalid }
            let entry = entries[entryIndex]
            try SharedLookup(text: term, entry: entry, meaning: entry.meanings[meaningIndex]).enqueue(in: inbox)
            return []
        }
        return entries
    }
}
