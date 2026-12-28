import AppIntents
import SwiftUI
import WidgetKit

private struct FlashEntry: TimelineEntry {
    let date: Date
    var card: FlashDeck.Card?
    var revealed = false
    var note: String?
    var next: Date?
}

private actor FlashSession {
    static let shared = FlashSession()
    private var repository: LocalVocabulary?
    private var sync: Bool?
    private var busy = false
    private nonisolated var defaults: UserDefaults? { UserDefaults(suiteName: ReviewSnapshot.group) }

    private nonisolated func deck() throws -> FlashDeck {
        guard let file = FlashDeck.file else { throw LookupFailure.unavailable }
        return try JSONDecoder().decode(FlashDeck.self, from: Data(contentsOf: file))
    }

    private nonisolated func eligible(_ deck: FlashDeck, at date: Date) -> [FlashDeck.Card] {
        deck.cards.filter { ($0.due ?? .distantPast) <= date }
    }

    nonisolated func current() -> FlashEntry {
        let now = Date()
        guard let deck = try? deck() else { return FlashEntry(date: now, note: "Mở LexiFlow để cập nhật") }
        let ready = eligible(deck, at: now)
        let selected = defaults?.string(forKey: "flash.selected")
        let card = ready.first { $0.token == selected } ?? ready.first
        let next = deck.cards.compactMap(\.due).filter { $0 > now }.min()
        let note = defaults?.string(forKey: "flash.error")
        return FlashEntry(date: now, card: card, revealed: card != nil && defaults?.string(forKey: "flash.answer") == card?.token,
                          note: note ?? (deck.cards.isEmpty ? "Mở LexiFlow để thêm từ" : nil), next: next)
    }

    private func library() throws -> LocalVocabulary {
        guard let root = VocabularyStore.groupRoot else { throw LookupFailure.unavailable }
        let enabled = try JSONDecoder().decode(Bool.self, from: Data(contentsOf: root.appendingPathComponent("LibraryStore.json")))
        if let repository, sync == enabled { return repository }
        let config = VocabularyStore.configuration(sync: enabled)
        guard config.url.resolvingSymlinksInPath().path.hasPrefix(root.resolvingSymlinksInPath().path + "/"),
              FileManager.default.fileExists(atPath: config.url.path) else { throw LookupFailure.unavailable }
        let repo = LocalVocabulary(sharedStore: try VocabularyStore.open(config),
                                   replayReviews: enabled || defaults?.bool(forKey: "replayWidgetReviews") == true)
        repository = repo
        sync = enabled
        return repo
    }

    func perform(_ command: String, token: String) async {
        guard !busy, let card = current().card, card.token == token else { return }
        busy = true
        defer {
            busy = false
            WidgetCenter.shared.reloadTimelines(ofKind: FlashDeck.kind)
        }
        defaults?.removeObject(forKey: "flash.error")
        do {
            switch command {
            case "flip":
                defaults?.set(token, forKey: "flash.selected")
                defaults?.set(current().revealed ? nil : token, forKey: "flash.answer")
            case "next":
                let cards = eligible(try deck(), at: .now)
                guard let index = cards.firstIndex(where: { $0.token == token }) else { return }
                defaults?.set(cards[(index + 1) % cards.count].token, forKey: "flash.selected")
                defaults?.removeObject(forKey: "flash.answer")
            case "again", "good":
                guard current().revealed else { return }
                let repo = try library()
                do {
                    _ = try await repo.submit(senseID: card.id, expectedCount: card.count,
                                              rating: command == "again" ? .again : .good, at: .now)
                } catch ReviewError.stale {
                    defaults?.set("Thẻ đã thay đổi", forKey: "flash.error")
                }
                defaults?.removeObject(forKey: "flash.selected")
                defaults?.removeObject(forKey: "flash.answer")
                try await FlashDeck.publish(repo.all())
            default: return
            }
        } catch {
            defaults?.set("Mở app để cập nhật", forKey: "flash.error")
        }
    }
}

struct FlashcardAction: AppIntent {
    static let title: LocalizedStringResource = "Ôn thẻ LexiFlow"
    static let isDiscoverable = false
    @Parameter(title: "Thẻ") var token: String
    @Parameter(title: "Thao tác") var command: String

    init() {}

    init(_ command: String, _ token: String) {
        self.command = command
        self.token = token
    }

    func perform() async throws -> some IntentResult {
        await FlashSession.shared.perform(command, token: token)
        return .result()
    }
}

private struct FlashProvider: TimelineProvider {
    func placeholder(in context: Context) -> FlashEntry {
        FlashEntry(date: .now, card: .init(id: UUID(), count: 0, due: nil,
            word: .init(lemma: "opportunity", meaning: "cơ hội", phonetic: "/ˌɒpəˈtjuːnəti/")))
    }

    func getSnapshot(in context: Context, completion: @escaping (FlashEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)) }
        else { completion(FlashSession.shared.current()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FlashEntry>) -> Void) {
        let entry = FlashSession.shared.current()
        completion(Timeline(entries: [entry], policy: entry.next.map { .after($0) } ?? .never))
    }
}

struct FlashcardWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: FlashDeck.kind, provider: FlashProvider()) { entry in
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("Flashcard", systemImage: "rectangle.stack.fill")
                    Spacer()
                    if let note = entry.note, entry.card != nil { Text(note) }
                    else if let card = entry.card { Text(card.count == 0 ? "Thẻ mới" : "Đến hạn") }
                }.font(.caption.bold()).foregroundStyle(.mint)
                if let card = entry.card {
                    HStack(alignment: .firstTextBaseline) {
                        Text(card.word.lemma).font(.system(.title2, design: .rounded, weight: .bold))
                        if let ipa = card.word.phonetic { Text(ipa).font(.subheadline).foregroundStyle(.mint) }
                    }.lineLimit(1).minimumScaleFactor(0.65).privacySensitive()
                    if entry.revealed {
                        Text(card.word.meaning).font(.subheadline).lineLimit(2).minimumScaleFactor(0.8).privacySensitive()
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        if entry.revealed {
                            action("Quên", "again", card, .orange)
                            action("Nhớ", "good", card, .mint)
                        } else {
                            action("Hiện nghĩa", "flip", card, .mint)
                        }
                        action("Tiếp →", "next", card, .white)
                    }
                } else {
                    Spacer()
                    Text(entry.note ?? "Đã ôn hết thẻ").font(.headline)
                    if let next = entry.next { Text("Lần ôn tiếp theo \(next.formatted(date: .abbreviated, time: .shortened))").font(.caption) }
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(.white)
            .containerBackground(for: .widget) { Color(red: 0.04, green: 0.19, blue: 0.21) }
            .widgetURL(URL(string: "lexiflow://review"))
        }
        .configurationDisplayName("Flashcard")
        .description("Lật thẻ và chấm Nhớ hoặc Quên ngay trên màn hình chính.")
        .supportedFamilies([.systemMedium])
    }

    private func action(_ label: String, _ command: String, _ card: FlashDeck.Card, _ color: Color) -> some View {
        Button(intent: FlashcardAction(command, card.token)) {
            Text(label).font(.subheadline.bold()).lineLimit(1).frame(maxWidth: .infinity, minHeight: 30)
                .foregroundStyle(Color(red: 0.03, green: 0.16, blue: 0.18))
        }.buttonStyle(.borderedProminent).tint(color)
    }
}
