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
    @State private var explanation: Explanation?
    @State private var showContext = false
    @State private var saveFailed = false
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
                    HStack(spacing: 8) {
                        TextField("Từ hoặc cụm từ tiếng Anh", text: $word)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .focused($focused).submitLabel(.search).onSubmit(search)
                        if !word.isEmpty {
                            Button("Xóa", systemImage: "xmark.circle.fill") {
                                word = ""
                                focused = true
                            }.foregroundStyle(.secondary)
                        }
                        Button("Tra từ", systemImage: "magnifyingglass", action: search)
                            .frame(minWidth: 44, minHeight: 44)
                            .foregroundStyle(.primary).disabled(!valid || loading)
                    }.labelStyle(.iconOnly).buttonStyle(.borderless)
                    if showContext {
                        TextField("Câu ngữ cảnh (tùy chọn)", text: $sentence, axis: .vertical)
                            .lineLimit(1...4)
                    }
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
                                HStack(alignment: .firstTextBaseline, spacing: 12) {
                                    Text(String(index + 1)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                                    Text(verbatim: meaning).frame(maxWidth: .infinity, alignment: .leading)
                                    if known {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                            .accessibilityLabel("Đã lưu")
                                    }
                                }.padding(.vertical, 4)
                            }
                        }
                    }
                    AppleExplanationView(request: request, entries: entries, onExplanation: { explanation = $0 })
                        .id(request.capturedAt)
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
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Câu ngữ cảnh", systemImage: showContext ? "text.bubble.fill" : "text.bubble") {
                        showContext.toggle()
                    }.disabled(!sentence.isEmpty)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let request, !loading, !entries.isEmpty || explanation != nil {
                    VStack(spacing: 6) {
                        if saveFailed { ErrorMessage(message: "Chưa lưu được. Hãy thử lại.") }
                        Button {
                            saveAll(request)
                        } label: {
                            Label(saving ? "Đang lưu…" : entries.isEmpty ? "Lưu giải thích" : "Lưu tất cả nghĩa",
                                  systemImage: "bookmark.fill")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 32)
                        }.buttonStyle(.borderedProminent).controlSize(.large).tint(StudyStyle.ink)
                    }.padding(.horizontal, 20).padding(.vertical, 10).background(.bar)
                }
            }
            .disabled(saving)
            .interactiveDismissDisabled(saving)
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
        explanation = nil
        saveFailed = false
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

    private func saveAll(_ item: CapturedText) {
        guard !saving else { return }
        saving = true
        saveFailed = false
        speaker.stop()
        Task { [entries, explanation] in
            defer { saving = false }
            do {
                try await model.saveAllMeanings(entries, explanation: explanation, selection: item)
                dismiss()
            } catch {
                saveFailed = true
            }
        }
    }
}
