import SwiftUI
import WidgetKit

struct ReviewEntry: TimelineEntry {
    let date: Date
    let snapshot: ReviewSnapshot?
    var recent = RecentLookups()
}

struct ReviewProvider: TimelineProvider {
    func placeholder(in context: Context) -> ReviewEntry {
        ReviewEntry(date: .now, snapshot: ReviewSnapshot([.distantPast, nil, nil], candidates: [
            .init(lemma: "breeze", meaning: "gió nhẹ", phonetic: "/bɹiz/"),
            .init(lemma: "dawn", meaning: "bình minh", phonetic: "/dɔn/")
        ]))
    }

    private func current() -> ReviewEntry {
        let snapshot = ReviewSnapshot.file.flatMap { url in
            try? JSONDecoder().decode(ReviewSnapshot.self, from: Data(contentsOf: url))
        }
        return ReviewEntry(date: .now, snapshot: snapshot, recent: .load())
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
                entries.append(ReviewEntry(date: date, snapshot: first.snapshot, recent: first.recent))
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
        let words = entry.recent.pair(at: entry.date, library: entry.snapshot)
        VStack(alignment: .leading, spacing: 3) {
            if words.isEmpty {
                Label("LexiFlow", systemImage: "rectangle.stack").font(.headline)
                Text("Mở app để thêm từ").font(.caption)
            } else {
                ForEach(words.indices, id: \.self) { index in
                    let word = words[index]
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(verbatim: word.lemma).bold().layoutPriority(1)
                            if let phonetic = word.phonetic {
                                Text(verbatim: phonetic).font(.system(size: 12))
                            }
                        }
                        .font(.system(size: 13))
                        Text(verbatim: word.meaning)
                            .font(.system(size: 11)).opacity(0.85)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityElement(children: .combine)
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
