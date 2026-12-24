import SwiftUI
import WidgetKit

struct ReviewEntry: TimelineEntry {
    let date: Date
    let snapshot: ReviewSnapshot?
}

struct ReviewProvider: TimelineProvider {
    func placeholder(in context: Context) -> ReviewEntry {
        ReviewEntry(date: .now, snapshot: ReviewSnapshot([.distantPast, nil, nil], candidates: [
            .init(lemma: "breeze", meaning: "gió nhẹ"),
            .init(lemma: "dawn", meaning: "bình minh")
        ]))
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
        if context.family == .accessoryRectangular {
            let step = ReviewSnapshot.interval
            let slot = floor(first.date.timeIntervalSince1970 / step)
            for offset in 1...24 {
                let date = Date(timeIntervalSince1970: (slot + Double(offset)) * step)
                entries.append(ReviewEntry(date: date, snapshot: first.snapshot))
            }
            completion(Timeline(entries: entries, policy: .atEnd))
            return
        }
        var next = first.date
        for date in first.snapshot?.dates ?? [] where date > next {
            next = max(date, next.addingTimeInterval(300))
            entries.append(ReviewEntry(date: next, snapshot: first.snapshot))
            if entries.count == 24 { break }
        }
        completion(Timeline(entries: entries, policy: entries.count == 24 ? .atEnd : .never))
    }
}

struct LockScreenWords: View {
    let entry: ReviewEntry

    var body: some View {
        let words = entry.snapshot?.pair(at: entry.date) ?? []
        VStack(alignment: .leading, spacing: 3) {
            if words.isEmpty {
                Label("LexiFlow", systemImage: "rectangle.stack").font(.headline)
                Text("Mở app để thêm từ").font(.caption)
            } else {
                ForEach(words.indices, id: \.self) { index in
                    let word = words[index]
                    HStack(spacing: 4) {
                        Text(verbatim: word.lemma).bold().layoutPriority(1)
                        Text(verbatim: word.meaning).foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .privacySensitive()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { AccessoryWidgetBackground() }
    }
}

struct ReviewWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ReviewEntry

    var body: some View {
        if family == .accessoryRectangular {
            LockScreenWords(entry: entry)
        } else {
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
        }
    }
}

@main struct ReviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ReviewSnapshot.kind, provider: ReviewProvider()) { entry in
            ReviewWidgetView(entry: entry)
                .widgetURL(URL(string: "lexiflow://review"))
        }
        .configurationDisplayName("Ôn tập")
        .description("Xem hai từ trên màn hình khóa hoặc số thẻ trên màn hình chính.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
