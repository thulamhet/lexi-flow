import Foundation
import Testing
import UserNotifications
@testable import LexiFlowiOS

@MainActor @Test func reminderRepeatsAtLocalTimeAndReplacesPreviousRequest() throws {
    let date = try #require(Calendar.current.date(bySettingHour: 19, minute: 35, second: 0, of: Date()))
    let request = ReminderSection.request(at: date)
    let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
    #expect(trigger.repeats)
    #expect(trigger.dateComponents == DateComponents(hour: 19, minute: 35))
    #expect(request.identifier == ReminderSection.request(at: date.addingTimeInterval(3600)).identifier)
}
