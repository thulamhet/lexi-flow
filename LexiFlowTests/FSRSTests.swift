import Foundation
import Testing
@testable import LexiFlow

@Test func matchesPyFSRS634WithoutFuzz() {
    let fixtures: [(ReviewRating, Double, Double, Double)] = [
        (.again, 0.212, 6.4133, 60),
        (.hard, 0.212, 7.604209769076838, 330),
        (.good, 0.24668918777567272, 7.5918339286046, 600),
        (.good, 0.2842063592758949, 7.579470463972833, 86400),
        (.easy, 2.880434081565851, 6.7558706590057716, 259200),
        (.hard, 6.298872794421173, 7.831624136317579, 518400),
        (.again, 1.052386441387329, 9.2724979678603, 600),
        (.hard, 1.052386441387329, 9.502278618767807, 900),
        (.good, 1.1020549938352522, 9.488004709445876, 86400),
        (.good, 1.925474311825099, 9.473745074033268, 172800)
    ]
    let id = UUID()
    var state: ReviewState?
    for (rating, stability, difficulty, interval) in fixtures {
        let now = state?.due ?? Date(timeIntervalSince1970: 0)
        let next = FSRS().schedule(id, previous: state, rating: rating, at: now)
        #expect(abs(next.stability - stability) < 1e-10)
        #expect(abs(next.difficulty - difficulty) < 1e-10)
        #expect(next.due.timeIntervalSince(now) == interval)
        state = next
    }
    #expect(state?.count == fixtures.count)
}

@Test func concurrentEventReplayIsStableAndIdempotent() {
    let id = UUID()
    let now = Date()
    func event(_ rating: ReviewRating) -> ReviewEvent {
        ReviewEvent(id: UUID(), senseID: id, date: now, rating: rating, elapsedDays: 0, scheduledDays: 0)
    }
    let first = event(.easy)
    let second = event(.again)
    let result = FSRS().reconcile([first, second, first])
    #expect(result[id]?.count == 2)
    #expect(result == FSRS().reconcile([second, first]))
}
