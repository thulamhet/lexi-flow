import Foundation
import WidgetKit

struct FlashDeck: Codable {
    static let kind = "LexiFlowFlashcard"

    struct Card: Codable {
        let id: UUID
        let count: Int
        let due: Date?
        let word: ReviewSnapshot.Word
        var token: String { "\(id.uuidString)-\(count)" }
    }

    let cards: [Card]

    static var file: URL? { VocabularyStore.groupRoot?.appendingPathComponent("flashcards.json") }

    static func publish(_ items: [VocabularySense]) throws {
        guard let file, let reviewFile = ReviewSnapshot.file else { throw LookupFailure.unavailable }
        let now = Date()
        let queue = GetDueReviews(items, at: now)
        let upcoming = items.filter { ($0.review?.due ?? now) > now }
            .sorted { ($0.review?.due ?? now) < ($1.review?.due ?? now) }
        let cards = (queue.due + queue.fresh + upcoming).map {
            Card(id: $0.id, count: $0.review?.count ?? 0, due: $0.review?.due,
                 word: .init(lemma: $0.entry.lemma, meaning: $0.explanation.meaningVI, phonetic: $0.explanation.phonetic))
        }
        let snapshot = ReviewSnapshot(items.map { $0.review?.due }, candidates: cards.map(\.word))
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        for (url, data, widget) in [(file, try encoder.encode(FlashDeck(cards: cards)), kind),
                                   (reviewFile, try encoder.encode(snapshot), ReviewSnapshot.kind)] {
            if data == (try? Data(contentsOf: url)) { continue }
            try data.write(to: url, options: .atomic)
            WidgetCenter.shared.reloadTimelines(ofKind: widget)
        }
    }
}
