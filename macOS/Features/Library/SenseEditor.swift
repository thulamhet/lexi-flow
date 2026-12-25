import SwiftUI

struct SenseEditor: View {
    let item: VocabularySense
    let model: LibraryViewModel
    @State private var draft: SenseEdit
    @State private var saving = false
    @State private var failure: String?
    @Environment(\.dismiss) private var dismiss

    init(item: VocabularySense, model: LibraryViewModel) {
        self.item = item
        self.model = model
        _draft = State(initialValue: SenseEdit(item.explanation))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Chỉnh sửa · " + item.entry.lemma).font(.title2.bold()).lineLimit(2)
            Form {
                Section("Nghĩa") {
                    TextField("Tiếng Việt", text: $draft.meaning, axis: .vertical).lineLimit(1...4)
                    TextField("Định nghĩa tiếng Anh", text: $draft.definition, axis: .vertical).lineLimit(1...5)
                }
                Section("Cụm từ thường dùng") {
                    TextField("Mỗi dòng một cụm từ", text: $draft.phrases, axis: .vertical).lineLimit(2...5)
                }
                Section("Ví dụ") {
                    TextField("Câu tiếng Anh", text: $draft.example, axis: .vertical).lineLimit(1...4)
                    TextField("Bản dịch", text: $draft.translation, axis: .vertical).lineLimit(1...4)
                }
                Section("Chủ đề IELTS") {
                    TextField("Chủ đề", text: $draft.topics, prompt: Text("Environment, Technology"))
                    Text("Ngăn cách các chủ đề bằng dấu phẩy.").font(.caption).foregroundStyle(.secondary)
                }
            }.formStyle(.grouped).disabled(saving)
            if let failure { Text(failure).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack {
                Text("Giữ nguyên câu gốc và lịch ôn.").foregroundStyle(.secondary)
                Spacer()
                Button("Hủy") { dismiss() }.keyboardShortcut(.cancelAction).disabled(saving)
                Button("Lưu thay đổi") {
                    saving = true
                    Task { await save() }
                }.keyboardShortcut(.defaultAction)
                    .disabled(saving || draft == SenseEdit(item.explanation))
            }
        }.padding(22).frame(width: 540, height: 540).interactiveDismissDisabled(saving)
    }

    private func save() async {
        defer { saving = false }
        do {
            try await model.edit(item.id, changes: draft)
            dismiss()
        } catch SenseEditError.duplicate {
            failure = "Nghĩa này đã có trong thư viện cho cùng từ và từ loại."
        } catch SenseEditError.emptyMeaning {
            failure = "Hãy nhập nghĩa tiếng Việt."
        } catch SenseEditError.orphanTranslation {
            failure = "Hãy nhập câu ví dụ tiếng Anh hoặc xóa bản dịch."
        } catch {
            failure = "Không thể lưu thay đổi. Hãy kiểm tra lại thư viện."
        }
    }
}
