import Foundation

struct StudyActivity: Sendable {
    struct Day: Equatable, Sendable {
        var newWords = 0
        var reviews = 0
    }

    let calendar: Calendar
    private var firstDays: [UUID: Date] = [:]
    private var days: [Date: Day] = [:]

    init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    mutating func record(entryID: UUID, at date: Date) {
        let day = calendar.startOfDay(for: date)
        days[day, default: Day()].reviews += 1
        if let previous = firstDays[entryID] {
            guard day < previous else { return }
            days[previous]?.newWords -= 1
        }
        firstDays[entryID] = day
        days[day, default: Day()].newWords += 1
    }

    func counts(on date: Date) -> Day {
        days[calendar.startOfDay(for: date)] ?? Day()
    }
}

struct DailyGoal: Sendable {
    static let standard = 10
    static let limits = 1...100
    let target: Int
    let learned: Int

    init(target: Int, learned: Int) {
        self.target = Self.limits.contains(target) ? target : Self.standard
        self.learned = learned
    }

    var remaining: Int { max(0, target - learned) }
    var fraction: Double { min(1, Double(learned) / Double(target)) }
}
