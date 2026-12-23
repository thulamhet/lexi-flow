import Foundation
import Testing
#if os(iOS)
@testable import LexiFlowiOS
#else
@testable import LexiFlow
#endif

@Test func matchesPyFSRS634WithoutFuzz() throws {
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
        let next = try SwiftFSRSScheduler().schedule(id, previous: state, rating: rating, at: now)
        #expect(abs(next.stability - stability) < 2e-7)
        #expect(abs(next.difficulty - difficulty) < 2e-8)
        #expect(next.due.timeIntervalSince(now) == interval)
        state = next
    }
    #expect(state?.count == fixtures.count)
}

@Test func concurrentEventReplayIsStableAndIdempotent() throws {
    let id = UUID()
    let now = Date()
    func event(_ rating: ReviewRating) -> ReviewEvent {
        ReviewEvent(id: UUID(), senseID: id, date: now, rating: rating, elapsedDays: 0, scheduledDays: 0)
    }
    let first = event(.easy)
    let second = event(.again)
    let result = try SwiftFSRSScheduler().reconcile([first, second, first])
    #expect(result[id]?.count == 2)
    #expect(try SwiftFSRSScheduler().reconcile([second, first]) == result)
}

@Test func learningAcrossUTCMidnightKeepsElapsedDayAndHardIntervals() throws {
    let id = UUID()
    let start = Date(timeIntervalSince1970: 86399)
    let scheduler = SwiftFSRSScheduler()
    let first = try scheduler.schedule(id, previous: nil, rating: .good, at: start)
    #expect(first.phase == .secondStep)
    let hard = try scheduler.schedule(id, previous: first, rating: .hard, at: first.due)
    #expect(hard.due.timeIntervalSince(first.due) == 600)
    #expect(hard.phase == .secondStep)
    #expect(abs(hard.stability - first.stability) < 1e-8)
    let again = try scheduler.schedule(id, previous: hard, rating: .again, at: hard.due)
    #expect(again.phase == .learning)
    #expect(again.due.timeIntervalSince(hard.due) == 60)
}

@Test func legacySnapshotCanContinueWithoutReplayingPriorEvents() throws {
    let payload = """
    {"senseID":"B1A5A88A-DA88-4225-9370-A16A517CD161","lastReview":0,"due":86400,
    "stability":0.2842063592758949,"difficulty":7.579470463972833,"phase":"review","count":4}
    """
    let old = try JSONDecoder().decode(ReviewState.self, from: Data(payload.utf8))
    let next = try SwiftFSRSScheduler().schedule(old.senseID, previous: old, rating: .easy, at: old.due)
    #expect(next.count == 5)
    #expect(next.phase == .review)
    #expect(next.due.timeIntervalSince(old.due) == 259200)
}
