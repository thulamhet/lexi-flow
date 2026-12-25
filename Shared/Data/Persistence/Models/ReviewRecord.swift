import Foundation
import SwiftData

@Model final class ReviewRecord {
    var id = UUID()
    var senseID = UUID()
    var date = Date()
    var linkedAttempt: UUID?
    var rating = 0
    var elapsedDays = 0
    var scheduledDays = 0.0

    func event(as idOverride: UUID) throws -> ReviewEvent {
        guard let grade = ReviewRating(rawValue: rating) else { throw ReviewError.corrupt }
        return ReviewEvent(id: id, senseID: idOverride, date: date, rating: grade,
                           elapsedDays: elapsedDays, scheduledDays: scheduledDays)
    }

    init(_ state: ReviewState, previous: ReviewState?, rating: ReviewRating) {
        senseID = state.senseID
        date = state.lastReview
        self.rating = rating.rawValue
        elapsedDays = Int(date.timeIntervalSince(previous?.lastReview ?? date) / 86400)
        scheduledDays = state.due.timeIntervalSince(date) / 86400
    }
}
