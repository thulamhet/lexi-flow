import Foundation
import SQLite3

actor SQLiteDictionary: DictionaryLookup {
    private let url: URL?

    init(url: URL? = Bundle.main.url(forResource: "Dictionary", withExtension: "sqlite")) {
        self.url = url
    }

    func entries(for text: String) throws -> [DictionaryEntry] {
        try Task.checkCancellation()
        guard let url else { throw LookupFailure.unavailable }
        let key = text.replacingOccurrences(of: "’", with: "'").lowercased()
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !key.isEmpty, key.count <= 150, !key.contains("\0") else { return [] }
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { throw LookupFailure.unavailable }
        let query = """
        SELECT lemma, pos, ipa, meanings, definitions
        FROM forms JOIN words ON word = id
        WHERE term = ? ORDER BY rank, word
        """
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK,
              sqlite3_bind_text(statement, 1, key, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self)) == SQLITE_OK
        else { throw LookupFailure.invalid }
        let decoder = JSONDecoder()
        var results: [DictionaryEntry] = []
        let parts = ["n":"noun", "v":"verb", "adj":"adjective", "adv":"adverb"]
        while true {
            try Task.checkCancellation()
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { return results }
            guard status == SQLITE_ROW else { throw LookupFailure.invalid }
            func field(_ index: Int32) -> String {
                guard let value = sqlite3_column_text(statement, index) else { return "" }
                return String(cString: value)
            }
            let meanings = try decoder.decode([String].self, from: Data(field(3).utf8))
            let definitions = try decoder.decode([String].self, from: Data(field(4).utf8))
            results.append(DictionaryEntry(lemma: field(0), part: parts[field(1)] ?? field(1),
                                           ipa: field(2), meanings: meanings, definitions: definitions))
        }
    }
}
