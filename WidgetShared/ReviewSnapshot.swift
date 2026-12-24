import Foundation

struct ReviewSnapshot: Codable, Equatable {
    static let kind = "LexiFlowReview"
    static let group = "group.com.nguyencongthu.lexiflow.ios"
    static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("reviews.json")
    }

    let fresh: Int
    let dates: [Date]

    struct Word: Codable, Equatable {
        let lemma: String
        let meaning: String
        var phonetic: String? = nil
    }

    private let words: [Word]?
    static let interval: TimeInterval = 30 * 60

    init(_ reviews: [Date?], candidates: [Word] = []) {
        var seen = Set<String>()
        var unique = [Word]()
        for candidate in candidates {
            let lemma = candidate.lemma.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !lemma.isEmpty, seen.insert(lemma.lowercased()).inserted else { continue }
            let ipa = candidate.phonetic?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            unique.append(Word(lemma: String(lemma.prefix(48)), meaning: String(candidate.meaning.prefix(80)),
                               phonetic: ipa.isEmpty ? nil : String(ipa.prefix(80))))
            if unique.count == 48 { break }
        }
        words = unique
        dates = reviews.compactMap { $0 }.sorted()
        fresh = reviews.count - dates.count
    }

    func pair(at date: Date) -> [Word] {
        guard let words, words.count > 2 else { return words ?? [] }
        let slot = Int(floor(date.timeIntervalSince1970 / Self.interval))
        let start = ((slot % words.count + words.count) * 2) % words.count
        return [words[start], words[(start + 1) % words.count]]
    }

    func due(at date: Date) -> Int {
        dates.firstIndex { $0 > date } ?? dates.count
    }
}
