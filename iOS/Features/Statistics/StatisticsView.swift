import Charts
import SwiftUI

struct StatisticsView: View {
    let model: LibraryViewModel

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { timeline in
                let now = timeline.date
                let calendar = Calendar.current
                let days = (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now)) }
                List {
                    if let failure = model.failure { ErrorMessage(message: failure) }
                    Section("Thư viện") {
                        LabeledContent("Từ vựng", value: String(Set(model.items.map(\.entry.id)).count))
                        LabeledContent("Nghĩa đã lưu", value: String(model.items.count))
                    }
                    if let activity = model.activity {
                        let streak = activity.streak(asOf: now)
                        Section("Chuỗi học") {
                            LabeledContent("Hiện tại", value: "\(streak.current) ngày")
                            LabeledContent("Dài nhất", value: "\(streak.longest) ngày")
                        }
                        Section("Lượt ôn trong 7 ngày") {
                            Chart(days, id: \.self) { day in
                                BarMark(x: .value("Ngày", day, unit: .day), y: .value("Lượt ôn", activity.counts(on: day).reviews))
                                    .foregroundStyle(AppColors.accent).cornerRadius(5)
                            }
                            .chartXAxis {
                                AxisMarks(values: days) { _ in AxisValueLabel(format: .dateTime.day()) }
                            }
                            .frame(height: 170).padding(.vertical)
                            LabeledContent("Lượt ôn hôm nay", value: String(activity.counts(on: now).reviews))
                            LabeledContent("Từ mới hôm nay", value: String(activity.counts(on: now).newWords))
                        }
                    }
                }
                .refreshable { await model.refreshAfterImport() }
            }
            .navigationTitle("Thống kê")
        }
    }
}
