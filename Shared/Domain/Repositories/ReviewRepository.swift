import Foundation

protocol ReviewRepository: Sendable {
    var scheduler: any ReviewScheduler { get }
    func submit(senseID: UUID, expectedCount: Int, rating: ReviewRating, at date: Date, linkedAttempt: UUID?) async throws -> ReviewState
    func record(_ event: LearningAttempt) async throws
    func learningHistory() async throws -> LearningHistory
    func activity(calendar: Calendar) async throws -> StudyActivity
    func history(senseID: UUID) async throws -> [ReviewEvent]
}
