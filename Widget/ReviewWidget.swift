import SwiftUI
import WidgetKit

struct ReviewEntry: TimelineEntry {
    let date: Date
    let snapshot: ReviewSnapshot?
}

struct ReviewProvider: TimelineProvider {
    func placeholder(in context: Context) -> ReviewEntry {
        ReviewEntry(date: .now, snapshot: ReviewSnapshot([.distantPast, nil, nil]))
    }

    private func current() -> ReviewEntry {
        let snapshot = ReviewSnapshot.file.flatMap { url in
            try? JSONDecoder().decode(ReviewSnapshot.self, from: Data(contentsOf: url))
        }
        return ReviewEntry(date: .now, snapshot: snapshot)
    }

    func getSnapshot(in context: Context, completion: @escaping (ReviewEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ReviewEntry>) -> Void) {
        let first = current()
        var entries = [first]
        var next = first.date
        for date in first.snapshot?.dates ?? [] where date > next {
            next = max(date, next.addingTimeInterval(300))
            entries.append(ReviewEntry(date: next, snapshot: first.snapshot))
            if entries.count == 24 { break }
        }
        completion(Timeline(entries: entries, policy: entries.count == 24 ? .atEnd : .never))
    }
}

@main struct ReviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ReviewSnapshot.kind, provider: ReviewProvider()) { entry in
            VStack(alignment: .leading, spacing: 5) {
                Label("LexiFlow", systemImage: "rectangle.stack.fill").font(.caption.bold()).foregroundStyle(.mint)
                Spacer()
                if let snapshot = entry.snapshot {
                    Text("\(snapshot.due(at: entry.date))").font(.largeTitle.bold()).monospacedDigit()
                    Text("Thẻ đến hạn").font(.subheadline.bold())
                    Text("\(snapshot.fresh) thẻ mới").font(.caption).foregroundStyle(.mint)
                } else {
                    Text("Mở LexiFlow để cập nhật").font(.subheadline.bold())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(.white)
            .containerBackground(for: .widget) { Color(red: 0.06, green: 0.16, blue: 0.23) }
            .widgetURL(URL(string: "lexiflow://review"))
        }
        .configurationDisplayName("Ôn tập")
        .description("Xem thẻ đến hạn và thẻ mới. Chạm để ôn tập.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
