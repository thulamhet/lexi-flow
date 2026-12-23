import SwiftUI

struct WordFormView: View {
    let model: LibraryViewModel
    let item: VocabularySense?
    @Environment(\.dismiss) private var dismiss
    @State private var lemma = ""
    @State private var part = ""
    @State private var meaning = ""
    @State private var sentence = ""
    @State private var error: String?
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Từ vựng") {
                    TextField("Từ tiếng Anh", text: $lemma).textInputAutocapitalization(.never).disabled(item != nil)
                    TextField("Từ loại", text: $part).textInputAutocapitalization(.never).disabled(item != nil)
                    TextField("Nghĩa tiếng Việt", text: $meaning, axis: .vertical)
                }
                if item == nil {
                    Section("Ngữ cảnh") {
                        TextField("Câu nguồn (tùy chọn)", text: $sentence, axis: .vertical)
                    }
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle(item == nil ? "Thêm từ" : "Sửa nghĩa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() }.disabled(saving) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        saving = true
                        Task { await save() }
                    }.disabled(saving || SaveVocabulary.key(lemma).isEmpty || SaveVocabulary.key(meaning).isEmpty)
                }
            }
            .interactiveDismissDisabled(saving)
            .onAppear {
                if let item {
                    lemma = item.entry.lemma
                    part = item.explanation.partOfSpeech
                    meaning = item.explanation.meaningVI
                }
            }
        }
    }

    private func save() async {
        defer { saving = false }
        do {
            if let item {
                var changes = SenseEdit(item.explanation)
                changes.meaning = meaning
                try await model.edit(item.id, changes: changes)
            } else {
                let word = lemma.trimmingCharacters(in: .whitespacesAndNewlines)
                let gloss = meaning.trimmingCharacters(in: .whitespacesAndNewlines)
                let source = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
                let entry = DictionaryEntry(lemma: word, part: part.trimmingCharacters(in: .whitespacesAndNewlines),
                                            ipa: "", meanings: [gloss], definitions: [])
                try await model.saveDictionary(entry, meaning: gloss, selection: CapturedText(
                    text: word, source: "LexiFlow iPhone", method: .manual, sentence: source.isEmpty ? nil : source))
            }
            dismiss()
        } catch SenseEditError.duplicate {
            error = "Nghĩa này đã có trong thư viện."
        } catch {
            self.error = "Không lưu được. Hãy tải lại thư viện và thử lại."
        }
    }
}
