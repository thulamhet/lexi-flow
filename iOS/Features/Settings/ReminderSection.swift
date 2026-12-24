import SwiftUI
import UserNotifications

struct ReminderSection: View {
    private static let id = "daily-review"
    private let center = UNUserNotificationCenter.current()
    @Environment(\.scenePhase) private var phase
    @State private var enabled = false
    @State private var time = Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var loaded = false
    @State private var busy = false
    @State private var denied = false
    @State private var failure: String?

    var body: some View {
        Section("Nhắc ôn tập") {
            Toggle("Nhắc mỗi ngày", isOn: Binding(get: { enabled }, set: { update($0, at: time) }))
            if enabled {
                DatePicker("Giờ nhắc", selection: Binding(get: { time }, set: { update(true, at: $0) }), displayedComponents: .hourAndMinute)
            }
            if denied {
                Link("Cho phép thông báo trong Cài đặt", destination: URL(string: UIApplication.openSettingsURLString)!)
            }
            if let failure { ErrorMessage(message: failure) }
        }
        .disabled(!loaded || busy)
        .task(id: phase) {
            guard phase == .active, !busy else { return }
            let requests = await center.pendingNotificationRequests()
            let status = await center.notificationSettings().authorizationStatus
            guard !Task.isCancelled, !busy else { return }
            denied = status == .denied
            let trigger = requests.first { $0.identifier == Self.id }?.trigger as? UNCalendarNotificationTrigger
            enabled = trigger != nil
            if let next = trigger?.nextTriggerDate() { time = next }
            loaded = true
        }
    }

    private func update(_ on: Bool, at date: Date) {
        busy = true
        failure = nil
        Task {
            defer { busy = false }
            guard on else {
                center.removePendingNotificationRequests(withIdentifiers: [Self.id])
                enabled = false
                return
            }
            do {
                denied = try await !center.requestAuthorization(options: [.alert, .sound])
                guard !denied else { return }
                try await center.add(Self.request(at: date))
                enabled = true
                time = date
            } catch {
                failure = error.localizedDescription
            }
        }
    }

    static func request(at date: Date) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "Đến giờ ôn từ"
        content.body = "Mở LexiFlow để ôn thẻ và duy trì chuỗi học."
        content.sound = .default
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }
}
