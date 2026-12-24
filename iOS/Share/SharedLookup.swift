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
        guard let folder, entry.meanings.contains(meaning), !meaning.isEmpty else { throw LookupFailure.invalid }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }
}
