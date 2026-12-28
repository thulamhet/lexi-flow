import SwiftUI

struct ShareLookupView: View {
    @State private var speaker = Pronunciation()
    @State private var term: String
    @State private var entries = [DictionaryEntry]()
    @State private var message: String?
    @State private var loading = false
    @State private var saved = false
    let finish: () -> Void

    init(text: String, finish: @escaping () -> Void) {
        _term = State(initialValue: SharedLookup.term(text))
        self.finish = finish
    }

    var body: some View {
        NavigationStack {
            List {
                if saved {
                    ContentUnavailableView("Đã lưu trên iPhone", systemImage: "checkmark.circle.fill",
                        description: Text("Mở LexiFlow để nhập từ vào thư viện."))
                } else {
                    TextField("Từ hoặc cụm từ tiếng Anh", text: $term)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    if loading { ProgressView() }
                    if let message { Text(message).foregroundStyle(.secondary) }
                    ForEach(entries, id: \.self) { entry in
                        Section {
                            ForEach(entry.meanings, id: \.self) { meaning in
                                Button {
                                    do {
                                        try SharedLookup(text: SharedLookup.term(term), entry: entry, meaning: meaning).enqueue()
                                        saved = true
                                    } catch {
                                        message = "Không lưu được từ. Hãy thử lại."
                                    }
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
                        Text("Chạm vào nghĩa để lưu. Từ điển thichhoc.com · CC BY-SA 4.0").font(.caption)
                    }
                }
            }
            .navigationTitle("LexiFlow")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Xong", action: finish) }
            .onDisappear { speaker.stop() }
            .task(id: term) { await search() }
        }
    }

    private func search() async {
        speaker.stop()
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
            entries = matches
            if matches.isEmpty { message = "Không tìm thấy từ. Bạn có thể sửa nội dung ở trên." }
        } catch {
            guard !Task.isCancelled else { return }
            message = "Không mở được từ điển."
        }
        loading = false
    }
}
