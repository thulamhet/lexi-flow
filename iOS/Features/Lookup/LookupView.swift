import SwiftUI

struct LookupView: View {
    let model: LibraryViewModel
    @State private var dictionary = SQLiteDictionary()
    @State private var speaker = Pronunciation()
    @State private var word = ""
    @State private var sentence = ""
    @State private var request: CapturedText?
    @State private var entries: [DictionaryEntry] = []
    @State private var loading = false
    @State private var error: String?
    @State private var saved: [SavedMeaning] = []
    @State private var saving = false
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    private let fromClipboard: Bool
    @State private var opened = false

    init(model: LibraryViewModel, copiedText: String? = nil) {
        self.model = model
        fromClipboard = copiedText != nil
        _word = State(initialValue: copiedText ?? "")
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Từ hoặc cụm từ tiếng Anh", text: $word)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .focused($focused).submitLabel(.search).onSubmit(search)
                    TextField("Câu ngữ cảnh (tùy chọn)", text: $sentence, axis: .vertical)
                        .lineLimit(1...4)
                    Button(action: search) {
                        Label("Tra từ", systemImage: "magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent).disabled(!valid || loading)
                } footer: {
                    if word.count > 150 || sentence.count > 500 {
                        Text("Tối đa 150 ký tự cho từ và 500 ký tự cho câu.")
                    }
                }
                if let error { ErrorMessage(message: error) }
                if loading { ProgressView("Đang tra từ…") }
                if let request, !loading {
                    if entries.isEmpty && error == nil {
                        Text("Không tìm thấy “\(request.text)” trong từ điển.").foregroundStyle(.secondary)
                    }
                    AppleExplanationView(request: request, entries: entries) { value in
                        try await model.save(value, selection: request)
                    }
                        .id(request.capturedAt)
                    ForEach(entries, id: \.self) { entry in
                        Section {
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(entry.lemma).font(.title2.bold())
                                    Text([entry.part, entry.ipa].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Phát âm", systemImage: "speaker.wave.2") { speaker.play(entry.lemma) }
                                    .labelStyle(.iconOnly).buttonStyle(.borderless)
                            }
                            ForEach(entry.meanings.indices, id: \.self) { index in
                                let meaning = entry.meanings[index]
                                let known = saved.contains {
                                    SaveVocabulary.key($0.lemma) == SaveVocabulary.key(entry.lemma) &&
                                    SaveVocabulary.key($0.meaning) == SaveVocabulary.key(meaning)
                                }
                                Button {
                                    save(request) { try await model.saveDictionary(entry, meaning: meaning, selection: request) }
                                } label: {
                                    HStack {
                                        Text(meaning).foregroundStyle(.primary)
                                        Spacer()
                                        Image(systemName: known ? "checkmark.circle.fill" : "plus.circle")
                                    }
                                }.disabled(saving).accessibilityHint(known ? "Lưu thêm ngữ cảnh" : "Lưu vào thư viện")
                            }
                        }
                    }
                }
                Section {
                    NavigationLink("Từ điển Thích Học · CC BY-SA 4.0") {
                        ScrollView {
                            if let url = Bundle.main.url(forResource: "DictionaryCredits", withExtension: "txt"),
                               let text = try? String(contentsOf: url, encoding: .utf8) {
                                Text(text).textSelection(.enabled).padding()
                            }
                        }.navigationTitle("Nguồn từ điển")
                    }.font(.footnote)
                }
            }
            .navigationTitle("Tra từ")
            .toolbar { Button("Xong") { dismiss() } }
            .onAppear {
                guard !opened else { return }
                opened = true
                if fromClipboard && valid {
                    search()
                } else {
                    if fromClipboard && word.isEmpty {
                        error = "Hãy sao chép một từ tiếng Anh hoặc dán vào ô tra từ."
                    }
                    focused = true
                }
            }
            .onDisappear { speaker.stop() }
            .onChange(of: word) { reset() }
            .onChange(of: sentence) { reset() }
            .task(id: model.savedRevision) {
                if let request { await refreshSaved(request) }
            }
            .task(id: request?.capturedAt) {
                guard let request else { return }
                do {
                    let matches = try await dictionary.entries(for: request.text)
                    guard !Task.isCancelled else { return }
                    entries = matches
                    loading = false
                    await refreshSaved(request)
                } catch {
                    guard !Task.isCancelled else { return }
                    loading = false
                    self.error = "Không mở được từ điển."
                }
            }
        }
    }

    private var valid: Bool {
        !SaveVocabulary.key(word).isEmpty && word.count <= 150 && sentence.count <= 500
    }

    private func reset() {
        request = nil
        entries = []
        saved = []
        loading = false
        error = nil
        speaker.stop()
    }

    private func search() {
        guard valid else { return }
        reset()
        focused = false
        loading = true
        let context = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        request = CapturedText(text: word.trimmingCharacters(in: .whitespacesAndNewlines),
                               source: "LexiFlow iPhone", method: .manual, sentence: context.isEmpty ? nil : context)
    }

    private func refreshSaved(_ item: CapturedText) async {
        let values = try? await model.saved(lemmas: entries.map(\.lemma))
        if request?.capturedAt == item.capturedAt { saved = values ?? [] }
    }

    private func save(_ item: CapturedText, action: @escaping @MainActor () async throws -> Void) {
        saving = true
        Task {
            defer { saving = false }
            do {
                try await action()
                await refreshSaved(item)
            } catch {
                if request?.capturedAt == item.capturedAt { self.error = "Không lưu được nghĩa này." }
            }
        }
    }
}
