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
