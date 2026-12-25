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
        attempts = ordered.filter { !($0.linkedAttempt.map(seen.contains) ?? false) }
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
