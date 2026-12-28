import Foundation

struct SharedLookup: Codable {
    let text: String
    let entry: DictionaryEntry
    let meaning: String

    static var inbox: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: ReviewSnapshot.group)?
            .appendingPathComponent("SharedWords", isDirectory: true)
    }

    static func term(_ raw: String) -> String {
        raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .trimmingCharacters(in: .punctuationCharacters)
    }

    func enqueue(in folder: URL? = inbox) throws {
        try Self.enqueue([self], in: folder)
    }

    static func enqueue(_ items: [SharedLookup], in folder: URL? = inbox) throws {
        guard let folder, !items.isEmpty,
              items.allSatisfy({ !$0.meaning.isEmpty && $0.entry.meanings.contains($0.meaning) })
        else { throw LookupFailure.invalid }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
        let data = try items.count == 1 ? JSONEncoder().encode(items[0]) : JSONEncoder().encode(items)
        try data.write(to: url, options: .atomic)
    }
}

struct SharedExplanation: Codable {
    let text: String
    let value: Explanation

    func enqueue() throws {
        guard let folder = SharedLookup.inbox else { throw LookupFailure.unavailable }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension("explanation")
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }
}
