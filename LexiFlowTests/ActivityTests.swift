import Foundation
import Testing
@testable import LexiFlow

@Test func dailyGoalCountsOnlyFirstStudyOfEachWordAcrossSenses() {
    var activity = StudyActivity()
    let now = Date()
    let yesterday = activity.calendar.date(byAdding: .day, value: -1, to: now)!
    let bank = UUID()
    activity.record(entryID: bank, at: now)
    activity.record(entryID: bank, at: yesterday)
    activity.record(entryID: bank, at: now)
    activity.record(entryID: UUID(), at: now)
    #expect(activity.counts(on: yesterday) == .init(newWords: 1, reviews: 1))
    #expect(activity.counts(on: now) == .init(newWords: 1, reviews: 3))
}

@Test func dailyGoalAllowsExtraWordsWithoutOverfilling() {
    #expect(DailyGoal(target: 0, learned: 0).target == 10)
    #expect(DailyGoal(target: 10, learned: 7).remaining == 3)
    let complete = DailyGoal(target: 5, learned: 8)
    #expect(complete.learned == 8)
    #expect(complete.remaining == 0)
    #expect(complete.fraction == 1)
}

@Test func streakSurvivesUntilMidnightThenResetsAfterAMissedDay() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 12)))
    func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: start)! }
    var activity = StudyActivity(calendar: calendar)
    #expect(activity.streak(asOf: start) == .init())
    let id = UUID()
    for offset in [0, 1, 1, 2, 5] { activity.record(entryID: id, at: day(offset)) }
    #expect(activity.streak(asOf: day(2)) == .init(current: 3, longest: 3))
    #expect(activity.streak(asOf: day(3)) == .init(current: 3, longest: 3))
    #expect(activity.streak(asOf: day(4)) == .init(current: 0, longest: 3))
    #expect(activity.streak(asOf: day(5)) == .init(current: 1, longest: 3))
    #expect(activity.counts(on: day(2)).newWords == 0)
}

@Test func vietnameseMidnightStartsANewStudyDay() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "Asia/Ho_Chi_Minh"))
    let midnight = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
    var activity = StudyActivity(calendar: calendar)
    activity.record(entryID: UUID(), at: midnight.addingTimeInterval(-1))
    #expect(activity.counts(on: midnight).reviews == 0)
    activity.record(entryID: UUID(), at: midnight)
    #expect(activity.streak(asOf: midnight).current == 2)
}
