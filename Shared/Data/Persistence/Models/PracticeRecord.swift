import Foundation
import SwiftData

@Model final class PracticeRecord {
    var id = UUID()
    var senseID = UUID()
    var date = Date()
    var kind = ""
    var correct = false
    var response = ""
    var expected = ""
    var session: UUID?

    init(_ event: LearningAttempt) {
        id = event.id
        senseID = event.senseID
        date = event.date
        kind = event.kind.rawValue
        correct = event.correct
        response = event.response
        expected = event.expected
        session = event.session
    }
}
