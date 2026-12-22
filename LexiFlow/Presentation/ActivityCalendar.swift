import SwiftUI

struct ActivityCalendar: View {
    let activity: StudyActivity
    let now: Date
    private let labels = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]

    var body: some View {
        let calendar = activity.calendar
        let today = calendar.startOfDay(for: now)
        let offset = (calendar.component(.weekday, from: today) + 5) % 7
        let streak = activity.streak(asOf: now)
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Lịch ôn tập").font(.title2.bold())
                Spacer()
                Label("Chuỗi \(streak.current) ngày", systemImage: "flame.fill").foregroundStyle(.orange)
                Label("Kỷ lục \(streak.longest) ngày", systemImage: "trophy.fill").foregroundStyle(.teal)
            }.font(.headline)
            HStack(alignment: .top, spacing: 5) {
                VStack(spacing: 4) {
                    Text(" ").frame(height: 16)
                    ForEach(labels, id: \.self) { label in
                        Text(label).frame(height: 16)
                    }
                }.font(.caption).foregroundStyle(.secondary)
                ForEach(-19...0, id: \.self) { week in
                    VStack(spacing: 4) {
                        let start = 7 * week - offset
                        if let monday = calendar.date(byAdding: .day, value: start, to: today) {
                            let month = calendar.component(.month, from: monday)
                            Text(calendar.component(.day, from: monday) <= 7 ? "T\(month)" : "")
                                .font(.caption2).foregroundStyle(.secondary).frame(height: 16)
                        }
                        ForEach(0..<7, id: \.self) { n in
                            if let day = calendar.date(byAdding: .day, value: start + n, to: today), day <= today {
                                cell(day, today: today)
                            } else {
                                Color.clear.frame(height: 16)
                            }
                        }
                    }
                }
            }
            HStack(spacing: 5) {
                Text("20 tuần gần đây")
                Spacer()
                Text("Ít")
                ForEach([0, 1, 5, 10, 20], id: \.self) { count in
                    RoundedRectangle(cornerRadius: 3).fill(color(count)).frame(width: 16, height: 16)
                }
                Text("Nhiều")
            }.font(.caption).foregroundStyle(.secondary)
        }.padding(24).surface()
    }

    private func cell(_ day: Date, today: Date) -> some View {
        let counts = activity.counts(on: day)
        let label = day.formatted(date: .abbreviated, time: .omitted)
            + " · \(counts.reviews) lượt ôn · \(counts.newWords) từ mới"
        return RoundedRectangle(cornerRadius: 4)
            .fill(color(counts.reviews)).frame(maxWidth: .infinity).frame(height: 16)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(day == today ? Color.primary : .clear, lineWidth: 1.5))
            .help(label).accessibilityElement().accessibilityLabel(label)
    }

    private func color(_ count: Int) -> Color {
        switch count {
        case 0: .secondary.opacity(0.12)
        case 1...4: .teal.opacity(0.3)
        case 5...9: .teal.opacity(0.55)
        case 10...19: .teal.opacity(0.8)
        default: .teal
        }
    }
}
