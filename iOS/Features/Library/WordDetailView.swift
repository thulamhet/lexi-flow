import SwiftUI

struct WordDetailView: View {
    let model: LibraryViewModel
    let id: UUID
    @Binding var path: [UUID]
    @State private var editing: VocabularySense?
    @State private var deleting = false

    var body: some View {
        Group {
            if let item = model.items.first(where: { $0.id == id }) {
                List {
                    Section(item.explanation.partOfSpeech) {
                        Text(item.explanation.meaningVI).font(AppTypography.meaning)
                        if !item.explanation.collocations.isEmpty {
                            Text(item.explanation.collocations.joined(separator: " · ")).textSelection(.enabled)
                        }
                        let lines = [item.explanation.phonetic, item.explanation.definitionEN,
                                     item.explanation.example, item.explanation.exampleTranslation]
                        ForEach(lines.indices, id: \.self) { index in
                            if !lines[index].isEmpty { Text(lines[index]) }
                        }
                    }
                    if let review = item.review {
                        Section("Ôn tập") {
                            LabeledContent("Lượt ôn", value: String(review.count))
                            LabeledContent("Lần tới", value: review.due.formatted())
                        }
                    }
                    if let failure = model.failure { ErrorMessage(message: failure) }
                    Section("Nguồn") {
                        ForEach(item.contexts) { context in
                            VStack(alignment: .leading, spacing: AppSpacing.source) {
                                Text(context.sentence ?? context.selectedText)
                                Text(context.application).font(AppTypography.metadata).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section {
                        Button("Sửa nghĩa") { editing = item }
                        Button("Xóa nghĩa", role: .destructive) { deleting = true }
                    }
                }
                .confirmationDialog("Xóa nghĩa và lịch sử ôn trên các thiết bị đồng bộ?", isPresented: $deleting, titleVisibility: .visible) {
                    Button("Xác nhận xóa", role: .destructive) {
                        Task {
                            await model.delete(item)
                            if model.failure == nil && path.last == id { path.removeLast() }
                        }
                    }
                }
                .navigationTitle(item.entry.lemma)
                .toolbar {
                    Button("Yêu thích", systemImage: item.entry.favorite ? "star.fill" : "star") {
                        Task { await model.toggle(item.entry) }
                    }
                }
            } else {
                ContentUnavailableView("Nghĩa không còn trong thư viện", systemImage: "book.closed")
            }
        }
        .sheet(item: $editing) { WordFormView(model: model, item: $0) }
    }
}
