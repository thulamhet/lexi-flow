import SwiftUI

struct StatisticsView: View {
    let model: LibraryViewModel

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { timeline in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if let failure = model.failure { ErrorMessage(message: failure) }
                        if let activity = model.activity {
                            let streak = activity.streak(asOf: timeline.date)
                            VStack(alignment: .leading, spacing: 10) {
                                Label("Chuỗi học hiện tại", systemImage: "flame.fill").font(.headline)
                                Text("\(streak.current) ngày")
                                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                                Label("Kỷ lục · \(streak.longest) ngày", systemImage: "trophy.fill")
                            }
                            .padding(20).frame(maxWidth: .infinity, alignment: .leading)
                            .foregroundStyle(.white).background(StudyStyle.banner, in: RoundedRectangle(cornerRadius: 22))
                            WeeklyProgress(activity: activity, now: timeline.date)
                        }
                        VStack(alignment: .leading, spacing: 14) {
                            Label("Thư viện", systemImage: "books.vertical.fill").font(.headline)
                            LabeledContent("Từ vựng", value: String(Set(model.items.map(\.entry.id)).count))
                            LabeledContent("Nghĩa đã lưu", value: String(model.items.count))
                        }.padding(20).background(.background, in: RoundedRectangle(cornerRadius: 20))
                    }.padding()
                }
                .background(Color(.systemGroupedBackground))
                .refreshable { await model.refreshAfterImport() }
            }
            .navigationTitle("Thống kê")
        }
    }
}
