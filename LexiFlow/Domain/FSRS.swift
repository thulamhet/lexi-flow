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
    func schedule(_ id: UUID, previous: ReviewState?, rating: ReviewRating, at date: Date) -> ReviewState
}

struct FSRS: ReviewScheduler {
    private let weights = [0.212, 1.2931, 2.3065, 8.2956, 6.4133, 0.8334, 3.0194, 0.001,
                           1.8722, 0.1666, 0.796, 1.4835, 0.0614, 0.2629, 1.6483, 0.6014,
                           1.8729, 0.5425, 0.0912, 0.0658, 0.1542]

    private func initialDifficulty(_ grade: Double) -> Double {
        weights[4] + 1 - exp(weights[5] * (grade - 1))
    }

    private func stability(_ old: ReviewState, rating: ReviewRating, elapsed: Int) -> Double {
        let w = weights
        let s = old.stability
        let d = old.difficulty
        if elapsed == 0 {
            let scale = exp(w[17] * (Double(rating.rawValue) - 3 + w[18])) * pow(s, -w[19])
            return s * (rating == .again ? scale : max(1, scale))
        }
        let factor = pow(0.9, -1 / w[20]) - 1
        let recall = pow(1 + factor * Double(elapsed) / s, -w[20])
        if rating == .again {
            let lapse = w[11] * pow(d, -w[12]) * (pow(s + 1, w[13]) - 1) * exp((1 - recall) * w[14])
            return min(lapse, s / exp(w[17] * w[18]))
        }
        let modifier = rating == .hard ? w[15] : (rating == .easy ? w[16] : 1)
        let growth = exp(w[8]) * (11 - d) * pow(s, -w[9]) * expm1((1 - recall) * w[10])
        return s * (1 + growth * modifier)
    }

    private func step(_ phase: ReviewState.Phase, _ rating: ReviewRating, _ stability: Double) -> (ReviewState.Phase, TimeInterval) {
        switch (phase, rating) {
        case (.learning, .again), (.secondStep, .again): (.learning, 60)
        case (.learning, .hard): (.learning, 330)
        case (.learning, .good), (.secondStep, .hard): (.secondStep, 600)
        case (.review, .again), (.relearning, .again): (.relearning, 600)
        case (.relearning, .hard): (.relearning, 900)
        default: (.review, min(36500, max(1, stability.rounded(.toNearestOrEven))) * 86400)
        }
    }

    func schedule(_ id: UUID, previous: ReviewState?, rating: ReviewRating, at date: Date) -> ReviewState {
        let grade = Double(rating.rawValue)
        let difficulty: Double
        let strength: Double
        if let old = previous {
            let damped = old.difficulty - weights[6] * (grade - 3) * (10 - old.difficulty) / 9
            difficulty = weights[7] * initialDifficulty(4) + (1 - weights[7]) * damped
            let days = max(0, Int(date.timeIntervalSince(old.lastReview) / 86400))
            strength = max(0.001, stability(old, rating: rating, elapsed: days))
        } else {
            difficulty = initialDifficulty(grade)
            strength = weights[rating.rawValue - 1]
        }
        let (phase, delay) = step(previous?.phase ?? .learning, rating, strength)
        return ReviewState(senseID: id, lastReview: date, due: date.addingTimeInterval(delay),
                           stability: strength, difficulty: min(10, max(1, difficulty)), phase: phase,
                           count: (previous?.count ?? 0) + 1)
    }

    func reconcile(_ events: [ReviewEvent]) -> [UUID: ReviewState] {
        var seen = Set<UUID>()
        var results = [UUID: ReviewState]()
        let ordered = events.sorted { ($0.date, $0.id.uuidString) < ($1.date, $1.id.uuidString) }
        for event in ordered where seen.insert(event.id).inserted {
            results[event.senseID] = schedule(event.senseID, previous: results[event.senseID],
                                              rating: event.rating, at: event.date)
        }
        return results
    }
}
