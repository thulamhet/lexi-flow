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

    init(target: Int, learned: Int, items: [VocabularySense]) {
        let available = DailyLearningPlan.newWordTarget(target, items: items, learned: learned)
        self.target = available
        self.learned = learned
    }

    var remaining: Int { max(0, target - learned) }
    var fraction: Double { target == 0 ? 0 : min(1, Double(learned) / Double(target)) }
}

extension StudyActivity {
    struct Streak: Equatable, Sendable {
        var current = 0
        var longest = 0
    }

    func streak(asOf date: Date) -> Streak {
        let today = calendar.startOfDay(for: date)
        var result = Streak()
        var last: Date?
        for day in days.keys.sorted() where day <= today {
            let consecutive = last.map { calendar.dateComponents([.day], from: $0, to: day).day == 1 } ?? false
            result.current = consecutive ? result.current + 1 : 1
            result.longest = max(result.longest, result.current)
            last = day
        }
        if let last, last != today, calendar.dateComponents([.day], from: last, to: today).day != 1 {
            result.current = 0
        }
        return result
    }
}

extension StudyActivity {
    func learnedBeforeToday(_ entryID: UUID, at date: Date) -> Bool {
        guard let first = firstDays[entryID] else { return false }
        return first < calendar.startOfDay(for: date)
    }
}
