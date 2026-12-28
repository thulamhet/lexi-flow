import SwiftUI

struct AppleExplanationView: View {
    let request: CapturedText
    let entries: [DictionaryEntry]
    var expand: (() -> Void)? = nil
    let save: @MainActor (Explanation) async throws -> Void
    @State private var lookup = LookupVocabulary(provider: AppleVocabulary(), cache: MemoryCache())
    @State private var availability = AppleVocabulary.availability
    @State private var run: UUID?
    @State private var explanation: Explanation?
    @State private var message: String?
    @State private var saving = false
    @State private var saved = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Section("Apple Intelligence") {
            if let explanation {
                Text(explanation.meaningVI).font(.headline)
                Text([explanation.lemma, explanation.partOfSpeech, explanation.phonetic, explanation.cefrEstimate]
                    .joined(separator: " · ")).foregroundStyle(.secondary)
                Text(explanation.definitionEN)
                Text(explanation.example)
                Text(explanation.exampleTranslation).foregroundStyle(.secondary)
                Text("Cụm từ · " + explanation.collocations.joined(separator: ", "))
                Text("Đồng nghĩa · " + explanation.synonyms.joined(separator: ", "))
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
            } else if let availability {
                Text(availability).font(.footnote).foregroundStyle(.secondary)
            } else if run != nil {
                ProgressView("Đang phân tích…")
                Button("Hủy", role: .cancel) { run = nil }
            } else {
                Button("Giải thích bằng AI", systemImage: "sparkles") {
                    message = nil
                    expand?()
                    run = UUID()
                }
            }
            if let message { Text(message).foregroundStyle(.red) }
        }
        .onChange(of: phase) {
            if phase == .active { availability = AppleVocabulary.availability }
        }
        .task(id: run) {
            guard let token = run else { return }
            var input = LookupInput(selectedText: request.text, context: request.sentence)
            if !entries.isEmpty { input.dictionaryHints = entries.prefix(6).map { String($0.hint.prefix(220)) } }
            do {
                let value = try await lookup(input, model: AppleVocabulary.name)
                guard !Task.isCancelled, token == run else { return }
                explanation = value.grounded(in: entries)
            } catch {
                guard !Task.isCancelled, token == run else { return }
                message = AppleVocabulary.availability ?? "Không tạo được giải thích. Hãy thử lại."
            }
            run = nil
        }
    }
}
