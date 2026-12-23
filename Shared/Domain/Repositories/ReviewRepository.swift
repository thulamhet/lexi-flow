import Foundation

protocol ReviewRepository: Sendable {
    var scheduler: any ReviewScheduler { get }
    func submit(senseID: UUID, expectedCount: Int, rating: ReviewRating, at date: Date) async throws -> ReviewState
    func activity(calendar: Calendar) async throws -> StudyActivity
    func history(senseID: UUID) async throws -> [ReviewEvent]
}
