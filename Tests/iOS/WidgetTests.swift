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
