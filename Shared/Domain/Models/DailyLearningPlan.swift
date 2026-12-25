import Foundation

struct DailyLearningPlan {
    enum Kind: String, Identifiable {
        case review = "Ôn từ đến hạn"
        case fresh = "Học từ mới"
        case quiz = "Trắc nghiệm"
        case writing = "Luyện viết"
        case retry = "Luyện lại lỗi sai"
        var id: Self { self }
    }

    struct Mission: Identifiable {
        let id: Kind
        let done: Int
        let target: Int
        var complete: Bool { done >= target }
    }

    let missions: [Mission]
    let writing: [VocabularySense]
    let retry: [VocabularySense]
    let direction: VocabularyQuiz.Direction
    var next: Mission? { missions.first { !$0.complete } }

    static func newWordTarget(_ target: Int, items: [VocabularySense], learned: Int) -> Int {
        let studied = Set(items.filter { $0.review != nil }.map(\.entry.id))
        let fresh = Set(items.map(\.entry.id)).subtracting(studied)
        return min(target, learned + fresh.count)
    }

    init(items: [VocabularySense], activity: StudyActivity?, history: LearningHistory, now: Date,
         newTarget: Int, quizTarget: Int, writingTarget: Int, retryTarget: Int, calendar: Calendar = .current) {
        let today = history.attempts.filter { calendar.isDate($0.date, inSameDayAs: now) }
        let learned = activity?.counts(on: now).newWords ?? 0
        let queue = GetDueReviews(items, at: now)
        let reviewed = items.filter { card in
            guard let state = card.review, calendar.isDate(state.lastReview, inSameDayAs: now) else { return false }
            return activity?.learnedBeforeToday(card.entry.id, at: now) == true
        }
        let pending = queue.due.filter { card in
            guard let date = card.review?.lastReview else { return false }
            return !calendar.isDate(date, inSameDayAs: now)
        }
        let written = Set(today.filter { $0.kind == .writing }.map(\.senseID))
        let retried = Set(today.filter { $0.kind == .retry }.map(\.senseID))
        let byID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        let remaining = history.mistakes.filter { !$0.resolved && !retried.contains($0.id) }
            .compactMap { byID[$0.id] }
        var lastWritten = [UUID: Date]()
        for attempt in history.attempts where attempt.kind == .writing {
            lastWritten[attempt.senseID] = attempt.date
        }
        let candidates = items.filter { !written.contains($0.id) }.sorted {
            (lastWritten[$0.id] ?? .distantPast) < (lastWritten[$1.id] ?? .distantPast)
        }
        writing = Array(candidates.prefix(max(0, writingTarget - written.count)))
        retry = Array(remaining.prefix(max(0, retryTarget - retried.count)))
        let english = VocabularyQuiz.capacity(items, direction: .english)
        let vietnamese = VocabularyQuiz.capacity(items, direction: .vietnamese)
        direction = english >= vietnamese ? .english : .vietnamese
        var rows = [Mission]()
        func add(_ kind: Kind, _ done: Int, _ target: Int) {
            if target > 0 { rows.append(Mission(id: kind, done: min(done, target), target: target)) }
        }
        add(.review, reviewed.count, reviewed.count + pending.count)
        add(.fresh, learned, Self.newWordTarget(newTarget, items: items, learned: learned))
        add(.quiz, today.filter { $0.kind == .quiz }.count, min(quizTarget, max(english, vietnamese)))
        add(.writing, written.count, min(writingTarget, items.count))
        add(.retry, retried.count, min(retryTarget, retried.count + remaining.count))
        missions = rows
    }
}
