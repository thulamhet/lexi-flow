import Foundation

struct LearningAttempt: Identifiable, Sendable {
    enum Kind: String, Sendable {
        case flash, quiz, cloze, writing, retry
    }

    let id: UUID
    let senseID: UUID
    let date: Date
    let kind: Kind
    let correct: Bool
    let response: String
    let expected: String
    let session: UUID?
    let linkedAttempt: UUID?

    init(id: UUID = UUID(), senseID: UUID, date: Date = .now, kind: Kind, correct: Bool,
         response: String = "", expected: String = "", session: UUID? = nil, linkedAttempt: UUID? = nil) {
        self.id = id
        self.senseID = senseID
        self.date = date
        self.kind = kind
        self.correct = correct
        self.response = String(response.prefix(500))
        self.expected = String(expected.prefix(500))
        self.session = session
        self.linkedAttempt = linkedAttempt
    }
}

struct LearningMistake: Identifiable, Sendable {
    var id: UUID { last.senseID }
    var last: LearningAttempt
    var count = 0
    var streak = 0
    var resolved: Bool { streak >= 3 }
}

struct LearningHistory: Sendable {
    private(set) var attempts: [LearningAttempt]
    private(set) var mistakes: [LearningMistake]

    init(_ events: [LearningAttempt] = [], calendar: Calendar = .current) {
        var seen = Set<UUID>()
        let ordered = events.sorted { ($0.date, $0.id.uuidString) < ($1.date, $1.id.uuidString) }
            .filter { seen.insert($0.id).inserted }
        let cloze = Dictionary(uniqueKeysWithValues: ordered.filter { $0.kind == .cloze }.map { ($0.id, $0) })
        attempts = ordered.filter { event in
            guard let linked = event.linkedAttempt, let answer = cloze[linked], answer.senseID == event.senseID else {
                return true
            }
            return answer.correct && !event.correct
        }
        var records = [UUID: LearningMistake]()
        var sessions = [UUID: Set<UUID>]()
        var days = [UUID: Date]()
        for event in attempts {
            let id = event.senseID
            let day = calendar.startOfDay(for: event.date)
            if !event.correct {
                var record = records[id] ?? LearningMistake(last: event)
                record.last = event
                record.count += 1
                record.streak = 0
                records[id] = record
                sessions[id] = Set([event.session].compactMap { $0 })
                days[id] = day
            } else if var record = records[id], !record.resolved {
                if let session = event.session {
                    guard sessions[id, default: []].insert(session).inserted else { continue }
                } else {
                    guard days[id] != day else { continue }
                    days[id] = day
                }
                record.streak += 1
                records[id] = record
            }
        }
        mistakes = records.values.sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return ($0.last.date, $0.id.uuidString) > ($1.last.date, $1.id.uuidString)
        }
    }
}

extension LearningHistory {
    func recentErrorCount(at date: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: date)) ?? date
        return attempts.filter { !$0.correct && $0.date >= start && $0.date <= date }.count
    }

    var confusions: [(pair: String, count: Int)] {
        var counts = [String: Int]()
        for event in attempts where event.kind == .quiz && !event.correct {
            let pair = [event.response, event.expected].sorted().joined(separator: " ↔ ")
            counts[pair, default: 0] += 1
        }
        var results: [(pair: String, count: Int)] = counts.map { ($0.key, $0.value) }
        results.sort { a, b in
            if a.count != b.count { return a.count > b.count }
            return a.pair < b.pair
        }
        return Array(results.prefix(5))
    }
}
