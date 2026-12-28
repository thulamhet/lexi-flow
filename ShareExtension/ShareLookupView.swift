import SwiftUI
import WidgetKit

struct ShareLookupView<Extra: View>: View {
    @State private var speaker = Pronunciation()
    @State private var term: String
    @State private var entries = [DictionaryEntry]()
    @State private var message: String?
    @State private var loading = false
    @State private var saving = false
    @State private var resultTerm = ""
    let initialTerm: String
    let embedded: Bool
    let finish: () -> Void
    let extra: (String, [DictionaryEntry]) -> Extra

    init(text: String, embedded: Bool = false, finish: @escaping () -> Void,
         @ViewBuilder extra: @escaping (String, [DictionaryEntry]) -> Extra = { _, _ in EmptyView() }) {
        initialTerm = SharedLookup.term(text)
        self.extra = extra
        _term = State(initialValue: SharedLookup.term(text))
        self.embedded = embedded
        self.finish = finish
    }

    var body: some View {
        NavigationStack {
            List {
                TextField("Từ hoặc cụm từ tiếng Anh", text: $term)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                if loading { ProgressView() }
                if let message { Text(message).foregroundStyle(.secondary) }
                if !loading, !resultTerm.isEmpty, resultTerm == SharedLookup.term(term) {
                    extra(resultTerm, entries).id(resultTerm)
                }
                ForEach(entries, id: \.self) { entry in
                    Section {
                        ForEach(entry.meanings, id: \.self) { meaning in
                            Button {
                                save([SharedLookup(text: resultTerm, entry: entry, meaning: meaning)])
                            } label: {
                                Label(meaning, systemImage: "plus.circle")
                            }
                        }
                    } header: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.lemma).font(.title3.bold()).foregroundStyle(.primary)
                                Text([entry.part, entry.ipa].filter { !$0.isEmpty }.joined(separator: " · "))
                            }
                            Spacer()
                            Button("Phát âm", systemImage: "speaker.wave.2.fill") { speaker.play(entry.lemma) }
                                .labelStyle(.iconOnly).frame(width: 44, height: 44)
                        }.textCase(nil)
                    }
                }
                if !entries.isEmpty {
                    Text("Save để lưu tất cả, hoặc chạm + để lưu từng nghĩa. Từ điển thichhoc.com · CC BY-SA 4.0").font(.caption)
                }
            }
            .navigationTitle(embedded ? "" : "LexiFlow")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !embedded {
                    ToolbarItem(placement: .cancellationAction) { Button("Hủy", action: finish) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save(entries.flatMap { entry in
                            entry.meanings.map { SharedLookup(text: resultTerm, entry: entry, meaning: $0) }
                        })
                    }
                    .accessibilityLabel("Lưu tất cả nghĩa")
                    .disabled(!entries.contains { !$0.meanings.isEmpty })
                }
            }
            .disabled(saving)
            .onDisappear { speaker.stop() }
            .task(id: term) { await search() }
        }
    }

    private func save(_ items: [SharedLookup]) {
        guard !saving, resultTerm == SharedLookup.term(term) else { return }
        saving = true
        speaker.stop()
        Task {
            do {
                try await ExtensionVocabulary.shared.save(items)
                if embedded, let item = items.first {
                    Self.remember(item.entry, meaning: item.meaning)
                }
                finish()
            } catch {
                saving = false
                message = "Không lưu được từ. Hãy thử lại."
            }
        }
    }

    private static func remember(_ entry: DictionaryEntry, meaning: String) {
        if RecentLookups.record(.init(lemma: entry.lemma, meaning: meaning, phonetic: entry.ipa)) {
            WidgetCenter.shared.reloadTimelines(ofKind: ReviewSnapshot.kind)
        }
    }

    private func search() async {
        speaker.stop()
        resultTerm = ""
        entries = []
        message = nil
        loading = false
        let key = SharedLookup.term(term)
        guard !key.isEmpty, key.count <= 150 else {
            message = "Chọn một từ hoặc cụm từ tối đa 150 ký tự."
            return
        }
        loading = true
        let app = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        let dictionary = SQLiteDictionary(url: app.appendingPathComponent("Dictionary.sqlite"))
        do {
            try await Task.sleep(for: .milliseconds(180))
            let matches = try await dictionary.entries(for: key)
            try Task.checkCancellation()
            resultTerm = key
            entries = matches
            if embedded, key == initialTerm, let entry = matches.first, let meaning = entry.meanings.first {
                Self.remember(entry, meaning: meaning)
            }
            if matches.isEmpty { message = "Không tìm thấy từ. Bạn có thể sửa nội dung ở trên." }
        } catch {
            guard !Task.isCancelled else { return }
            resultTerm = key
            message = "Không mở được từ điển."
        }
        loading = false
    }
}
