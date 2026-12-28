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

struct RecentLookups: Codable {
    struct Item: Codable {
        let word: ReviewSnapshot.Word
        let date: Date
    }

    private var items: [Item] = []
    private static var file: URL? {
        ReviewSnapshot.file?.deletingLastPathComponent().appendingPathComponent("recent-lookups.json")
    }

    static var enabled: Bool {
        UserDefaults(suiteName: ReviewSnapshot.group)?.object(forKey: "showRecentLookups") as? Bool ?? true
    }

    static func setEnabled(_ value: Bool) {
        UserDefaults(suiteName: ReviewSnapshot.group)?.set(value, forKey: "showRecentLookups")
        if !value, let file { try? FileManager.default.removeItem(at: file) }
    }

    static func load() -> Self {
        guard enabled, let file, let data = try? Data(contentsOf: file),
              let recent = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return recent
    }

    private func active(at date: Date) -> [Item] {
        items.filter { date.timeIntervalSince($0.date) < 86400 && $0.date <= date }
    }

    static func record(_ word: ReviewSnapshot.Word, at date: Date = .now) -> Bool {
        guard enabled, let file, !word.meaning.isEmpty,
              let clean = ReviewSnapshot([], candidates: [word]).pair(at: date).first else { return false }
        var recent = load()
        recent.items = Array(recent.active(at: date).filter {
            $0.word.lemma.lowercased() != clean.lemma.lowercased()
        }.prefix(11))
        recent.items.insert(Item(word: clean, date: date), at: 0)
        do {
            try JSONEncoder().encode(recent).write(to: file, options: .atomic)
            return true
        } catch { return false }
    }

    func pair(at date: Date, library: ReviewSnapshot?) -> [ReviewSnapshot.Word] {
        let recent = active(at: date)
        guard let latest = recent.first else { return library?.pair(at: date) ?? [] }
        let slot = Int(floor(date.timeIntervalSince1970 / ReviewSnapshot.interval)
                       - floor(latest.date.timeIntervalSince1970 / ReviewSnapshot.interval))
        let start = (slot * 2) % recent.count
        var result = [recent[start].word]
        if recent.count > 1 {
            result.append(recent[(start + 1) % recent.count].word)
        } else if let other = library?.pair(at: date).first(where: {
            $0.lemma.lowercased() != latest.word.lemma.lowercased()
        }) {
            result.append(other)
        }
        return result
    }
}
