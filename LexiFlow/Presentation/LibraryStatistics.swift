import Charts
import SwiftUI

struct LibraryStatistics: View {
    let items: [VocabularySense]

    private func statistic(_ label: String, value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).bold().monospacedDigit()
        }.accessibilityElement(children: .combine)
    }

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let dates = (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let words = Dictionary(grouping: items, by: \.entry.id).values.compactMap { $0.first?.entry }
        let days = Dictionary(grouping: words) { calendar.startOfDay(for: $0.created) }
        VStack(alignment: .leading, spacing: 18) {
            Text("Từ đã lưu trong 7 ngày qua").font(.title2.bold())
            Chart(dates, id: \.self) { day in
                let count = days[day]?.count ?? 0
                BarMark(x: .value("Ngày", day.formatted(.dateTime.day().month(.twoDigits))),
                        y: .value("Từ", count), width: .ratio(0.52))
                    .foregroundStyle(.teal).cornerRadius(5)
                    .annotation(position: .top) { Text("\(count)").font(.callout.bold()) }
            }.chartYAxis(.hidden).chartYScale(domain: 0...max(1, dates.map { days[$0]?.count ?? 0 }.max() ?? 0))
                .frame(height: 180).padding(.top, 16)
        }.padding(24).surface()
        VStack(alignment: .leading, spacing: 16) {
            Text("Thư viện hiện tại").font(.title2.bold())
            statistic("Lượt ôn FSRS", value: "\(items.reduce(0) { $0 + ($1.review?.count ?? 0) })")
            Divider()
            statistic("Nghĩa đã ôn", value: "\(items.filter { $0.review != nil }.count) / \(items.count)")
            Divider()
            statistic("Từ khác nhau", value: "\(words.count)")
            Divider()
            statistic("Nghĩa đã lưu", value: "\(items.count)")
            Divider()
            statistic("Ngữ cảnh đã lưu", value: "\(items.reduce(0) { $0 + $1.contexts.count })")
            Divider()
            statistic("Nghĩa có chủ đề IELTS", value: "\(items.filter { !$0.explanation.topics.isEmpty }.count)")
        }.padding(24).surface()
    }
}
