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
        let step = ReviewSnapshot.interval
        let slot = floor(first.date.timeIntervalSince1970 / step)
        let hasWords = !first.recent.pair(at: first.date, library: first.snapshot).isEmpty
        if context.family == .accessoryRectangular || hasWords {
            for offset in 1...24 {
                let date = Date(timeIntervalSince1970: (slot + Double(offset)) * step)
                entries.append(ReviewEntry(date: date, snapshot: first.snapshot, recent: first.recent))
            }
            completion(Timeline(entries: entries, policy: .atEnd))
            return
        }
        completion(Timeline(entries: entries, policy: .never))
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
            let words = entry.recent.pair(at: entry.date, library: entry.snapshot)
            let small = family == .systemSmall
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "book.pages.fill")
                    if !small { Text("LexiFlow") }
                    Spacer(minLength: 0)
                    if let snapshot = entry.snapshot {
                        Text("\(snapshot.due(at: entry.date)) đến hạn").monospacedDigit()
                        if !small { Text("· \(snapshot.fresh) thẻ mới") }
                    } else if small {
                        Text("LexiFlow")
                    }
                }
                .font(.caption.bold()).foregroundStyle(.mint).lineLimit(1).minimumScaleFactor(0.8)
                if words.isEmpty {
                    Spacer()
                    Text("Tra từ hoặc thêm từ vào LexiFlow").font(.subheadline.bold())
                    Spacer()
                } else {
                    ForEach(words.indices, id: \.self) { index in
                        let word = words[index]
                        if index > 0 { Divider().overlay(.white.opacity(0.22)) }
                        VStack(alignment: .leading, spacing: 1) {
                            let layout = small ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                               : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
                            layout {
                                Text(verbatim: word.lemma)
                                    .font(.system(size: small ? 14 : 17, weight: .bold, design: .rounded))
                                if let ipa = word.phonetic {
                                    Text(verbatim: ipa).font(.system(size: small ? 11 : 13)).foregroundStyle(.mint)
                                }
                            }
                            Text(verbatim: word.meaning).font(.system(size: small ? 12 : 14))
                        }
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine).privacySensitive()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(.white)
            .containerBackground(for: .widget) { Color(red: 0.06, green: 0.16, blue: 0.23) }
        }
    }
}

struct ReviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ReviewSnapshot.kind, provider: ReviewProvider()) { entry in
            ReviewWidgetView(entry: entry)
                .widgetURL(URL(string: "lexiflow://review"))
        }
        .configurationDisplayName("Ôn tập")
        .description("Xem từ, phiên âm và nghĩa trên màn hình chính và màn hình khóa.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

@main struct LexiFlowWidgets: WidgetBundle {
    var body: some Widget {
        ReviewWidget()
        FlashcardWidget()
    }
}
