import Foundation

enum ReviewError: Error {
    case stale, corrupt
}

protocol ReviewRepository: Sendable {
    var scheduler: any ReviewScheduler { get }
    func submit(senseID: UUID, expectedCount: Int, rating: ReviewRating, at date: Date) async throws -> ReviewState
    func activity(calendar: Calendar) async throws -> StudyActivity
    func history(senseID: UUID) async throws -> [ReviewEvent]
}

struct SubmitReview {
    let repository: any ReviewRepository

    func callAsFunction(_ card: VocabularySense, rating: ReviewRating, at date: Date) async throws -> ReviewState {
        try await repository.submit(senseID: card.id, expectedCount: card.review?.count ?? 0, rating: rating, at: date)
    }
}

struct GetDueReviews {
    let due: [VocabularySense]
    let fresh: [VocabularySense]
    let next: Date?

    init(_ items: [VocabularySense], at date: Date) {
        var scheduled = [(Date, VocabularySense)]()
        var pending = [VocabularySense]()
        var upcoming: Date?
        for item in items {
            guard let time = item.review?.due else {
                pending.append(item)
                continue
            }
            if time <= date {
                scheduled.append((time, item))
            } else if upcoming == nil || time < upcoming ?? date {
                upcoming = time
            }
        }
        due = scheduled.sorted { $0.0 < $1.0 }.map { $0.1 }
        fresh = pending
        next = upcoming
    }
}
