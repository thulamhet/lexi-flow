import Charts
import SwiftUI

struct WeeklyProgress: View {
    let activity: StudyActivity
    let now: Date
    @State private var newWords = false

    var body: some View {
        let calendar = activity.calendar
        let today = calendar.startOfDay(for: now)
        let days = (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let total = days.reduce(0) { $0 + count($1) }
        let unit = newWords ? "từ mới" : "lượt ôn"
        VStack(alignment: .leading, spacing: 16) {
            Text("7 ngày qua").font(.headline).foregroundStyle(.secondary)
            Text("\(total) \(unit)").font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()
            Picker("Hoạt động", selection: $newWords) {
                Text("Lượt ôn").tag(false)
                Text("Từ mới").tag(true)
            }.pickerStyle(.segmented).labelsHidden()
            if total == 0 {
                Label("Chưa có \(unit) trong 7 ngày qua.", systemImage: "chart.bar")
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 108)
            } else {
                Chart(days, id: \.self) { day in
                    BarMark(x: .value("Ngày", day, unit: .day), y: .value(unit, count(day)), width: .ratio(0.62))
                        .foregroundStyle(newWords ? Color.indigo.gradient : Color.teal.gradient)
                        .cornerRadius(5)
                }
                .chartXAxis {
                    AxisMarks(values: days) { _ in AxisValueLabel(format: .dateTime.day()) }
                }
                .chartYAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { value in
                        if let number = value.as(Double.self), number.rounded() == number {
                            AxisGridLine()
                            AxisValueLabel()
                        }
                    }
                }
                .frame(height: 170)
            }
            Divider()
            LabeledContent("Lượt ôn hôm nay", value: String(activity.counts(on: now).reviews))
            LabeledContent("Từ mới hôm nay", value: String(activity.counts(on: now).newWords))
        }
        .padding(20).background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private func count(_ day: Date) -> Int {
        let values = activity.counts(on: day)
        return newWords ? values.newWords : values.reviews
    }
}
