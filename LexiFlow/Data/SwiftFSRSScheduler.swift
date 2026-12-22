import Foundation
import FSRS

struct SwiftFSRSScheduler: ReviewScheduler {
    private let engine = FSRS(parameters: FSRSParameters(
        requestRetention: 0.9, maximumInterval: 36500, w: FSRSDefaults.defaultWv6,
        enableFuzz: false, enableShortTerm: true, learningSteps: ["1m", "10m"], relearningSteps: ["10m"]
    ))

    private func card(from state: ReviewState?, at date: Date) -> Card {
        guard let state else { return Card(due: date) }
        let phase: CardState = switch state.phase {
        case .learning, .secondStep: .learning
        case .review: .review
        case .relearning: .relearning
        }
        let days = floor(max(0, date.timeIntervalSince(state.lastReview)) / 86400)
        return Card(due: state.due, stability: state.stability, difficulty: state.difficulty,
                    learningSteps: state.phase == .secondStep ? 1 : 0, reps: state.count, state: phase,
                    lastReview: date.addingTimeInterval(-days * 86400))
    }

    func schedule(_ id: UUID, previous: ReviewState?, rating: ReviewRating, at date: Date) throws -> ReviewState {
        guard let grade = Rating(rawValue: rating.rawValue) else { throw ReviewError.corrupt }
        let result = try engine.next(card: card(from: previous, at: date), now: date, grade: grade).card
        let phase: ReviewState.Phase
        let delay: TimeInterval
        switch result.state {
        case .learning:
            phase = result.learningSteps == 1 ? .secondStep : .learning
            if rating == .hard {
                delay = phase == .secondStep ? 600 : 330
            } else {
                delay = result.due.timeIntervalSince(date).rounded()
            }
        case .relearning:
            phase = .relearning
            delay = result.due.timeIntervalSince(date).rounded()
        case .review:
            phase = .review
            delay = min(36500, max(1, result.stability.rounded(.toNearestOrEven))) * 86400
        case .new:
            throw ReviewError.corrupt
        }
        return ReviewState(senseID: id, lastReview: date, due: date.addingTimeInterval(delay),
                           stability: result.stability, difficulty: result.difficulty, phase: phase, count: result.reps)
    }
}
