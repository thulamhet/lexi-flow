import SwiftUI

struct AppleExplanationView: View {
    let request: CapturedText
    let entries: [DictionaryEntry]
    var expand: (() -> Void)? = nil
    var onExplanation: ((Explanation?) -> Void)? = nil
    var save: (@MainActor (Explanation) async throws -> Void)? = nil
    @State private var gemini = GeminiKey.read() != nil
    @State private var cache = MemoryCache()
    @State private var availability = AppleVocabulary.availability
    @State private var run: UUID?
    @State private var explanation: Explanation?
    @State private var message: String?
    @State private var saving = false
    @State private var saved = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Section(gemini ? "Gemini" : "Apple Intelligence") {
            if let explanation {
                Text(explanation.meaningVI).font(.headline)
                Text([explanation.lemma, explanation.partOfSpeech, explanation.phonetic, explanation.cefrEstimate]
                    .joined(separator: " · ")).foregroundStyle(.secondary)
                Text(explanation.definitionEN)
                Text(explanation.example)
                Text(explanation.exampleTranslation).foregroundStyle(.secondary)
                Text("Cụm từ · " + explanation.collocations.joined(separator: ", "))
                Text("Đồng nghĩa · " + explanation.synonyms.joined(separator: ", "))
                if let save {
                    Button(saved ? "Đã lưu" : "Lưu giải thích") {
                        saving = true
                        Task {
                            defer { saving = false }
                            do {
                                try await save(explanation)
                                saved = true
                                message = nil
                            } catch { message = "Không lưu được giải thích." }
                        }
                    }.disabled(saved || saving)
                }
            } else if !gemini, let availability {
                Text(availability).font(.footnote).foregroundStyle(.secondary)
                Text("Bạn có thể thêm API key trong LexiFlow → Cài đặt → Gemini.").font(.footnote)
            } else if run != nil {
                ProgressView("Đang phân tích…")
                Button("Hủy", role: .cancel) { run = nil }
            } else {
                Button(gemini ? "Giải thích bằng Gemini" : "Giải thích bằng AI", systemImage: "sparkles") {
                    message = nil
                    expand?()
                    run = UUID()
                }
            }
            if let message { Text(message).foregroundStyle(.red) }
        }
        .onChange(of: phase) {
            if phase == .active {
                availability = AppleVocabulary.availability
                let enabled = GeminiKey.read() != nil
                if gemini != enabled {
                    run = nil
                    explanation = nil
                    onExplanation?(nil)
                    message = nil
                    saved = false
                    gemini = enabled
                }
            }
        }
        .task(id: run) {
            guard let token = run else { return }
            var input = LookupInput(selectedText: request.text, context: request.sentence)
            if !entries.isEmpty { input.dictionaryHints = entries.prefix(6).map { String($0.hint.prefix(220)) } }
            do {
                let provider: any VocabularyProvider = gemini ? GeminiVocabulary() : AppleVocabulary()
                let lookup = LookupVocabulary(provider: provider, cache: cache)
                let value = try await lookup(input, model: gemini ? GeminiVocabulary.name : AppleVocabulary.name)
                guard !Task.isCancelled, token == run else { return }
                explanation = value.grounded(in: entries)
                onExplanation?(explanation)
            } catch {
                guard !Task.isCancelled, token == run else { return }
                if let failure = error as? GeminiVocabulary.Failure {
                    message = failure.message
                } else if gemini {
                    message = error is URLError ? "Không kết nối được Gemini. Kiểm tra mạng và thử lại." : "Gemini chưa trả được giải thích phù hợp. Hãy thử lại."
                } else {
                    message = AppleVocabulary.availability ?? "Không tạo được giải thích. Hãy thử lại."
                }
            }
            run = nil
        }
    }
}
