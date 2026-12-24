import Foundation
import Testing
@testable import LexiFlowiOS

@Test func snapshotCountsDueCardsAtTheDeadline() throws {
    let now = Date()
    let later = now.addingTimeInterval(60)
    let snapshot = ReviewSnapshot([later, nil, now, nil, now])
    #expect(snapshot.fresh == 2)
    #expect(snapshot.due(at: now) == 2)
    #expect(snapshot.due(at: later) == 3)
    let data = try JSONEncoder().encode(snapshot)
    #expect(try JSONDecoder().decode(ReviewSnapshot.self, from: data) == snapshot)
}

@Test func lockScreenPairsRotateAcrossOddDecksWithoutDuplicateLemmas() throws {
    let words = ["rain", "Rain", " ", "snow", "wind", "sun", "cloud"].map {
        ReviewSnapshot.Word(lemma: $0, meaning: "nghĩa")
    }
    let snapshot = ReviewSnapshot([], candidates: words)
    let start = Date(timeIntervalSince1970: 0)
    let restored = try JSONDecoder().decode(ReviewSnapshot.self, from: JSONEncoder().encode(snapshot))
    #expect(restored.pair(at: start).map(\.lemma) == ["rain", "snow"])
    #expect(restored.pair(at: start.addingTimeInterval(1799)) == restored.pair(at: start))
    #expect(restored.pair(at: start.addingTimeInterval(1800)).map(\.lemma) == ["wind", "sun"])
    #expect(restored.pair(at: start.addingTimeInterval(3600)).map(\.lemma) == ["cloud", "rain"])
    #expect(ReviewSnapshot([], candidates: Array(words.prefix(2))).pair(at: start).count == 1)
    let old = try JSONDecoder().decode(ReviewSnapshot.self, from: Data(#"{"fresh":0,"dates":[]}"#.utf8))
    #expect(old.pair(at: start).isEmpty)
}

@Test func widgetKeepsIPAAndReadsWordsSavedBeforePronunciationSupport() throws {
    let snapshot = ReviewSnapshot([], candidates: [
        .init(lemma: "dawn", meaning: "bình minh", phonetic: " /dɔn/ "),
        .init(lemma: "rain", meaning: "mưa", phonetic: "  ")
    ])
    let data = try JSONEncoder().encode(snapshot)
    let pair = try JSONDecoder().decode(ReviewSnapshot.self, from: data).pair(at: .now)
    #expect(pair.map(\.phonetic) == ["/dɔn/", nil])
    let old = Data(#"{"fresh":1,"dates":[],"words":[{"lemma":"rain","meaning":"mưa"}]}"#.utf8)
    let restored = try JSONDecoder().decode(ReviewSnapshot.self, from: old)
    #expect(restored.pair(at: .now) == [.init(lemma: "rain", meaning: "mưa")])
}
