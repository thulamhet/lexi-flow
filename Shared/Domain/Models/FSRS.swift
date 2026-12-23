import Foundation

enum ReviewRating: Int, Codable, CaseIterable, Sendable {
    case again = 1, hard, good, easy
}

struct ReviewState: Codable, Equatable, Sendable {
    enum Phase: String, Codable, Sendable {
        case learning, secondStep, review, relearning
    }

    let senseID: UUID
    let lastReview: Date
    let due: Date
    let stability: Double
    let difficulty: Double
    let phase: Phase
    let count: Int
}

struct ReviewEvent: Identifiable, Equatable, Sendable {
    let id: UUID
    let senseID: UUID
    let date: Date
    let rating: ReviewRating
    let elapsedDays: Int
    let scheduledDays: Double
}

protocol ReviewScheduler: Sendable {
    func schedule(_ id: UUID, previous: ReviewState?, rating: ReviewRating, at date: Date) throws -> ReviewState
}

extension ReviewScheduler {
    func reconcile(_ events: [ReviewEvent]) throws -> [UUID: ReviewState] {
        var seen = Set<UUID>()
        var results = [UUID: ReviewState]()
        let ordered = events.sorted { ($0.date, $0.id.uuidString) < ($1.date, $1.id.uuidString) }
        for event in ordered where seen.insert(event.id).inserted {
            results[event.senseID] = try schedule(event.senseID, previous: results[event.senseID],
                                              rating: event.rating, at: event.date)
        }
        return results
    }
}
