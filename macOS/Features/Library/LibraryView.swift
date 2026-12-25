import SwiftUI

struct LibraryView: View {
    let model: LibraryViewModel
    @State private var search = ""
    @State private var favorites = false
    @State private var alphabetical = false
    @Binding var selected: UUID?
    @Binding var topic: String?
    @State private var editing: VocabularySense?
    @State private var deleting: VocabularySense?

    private var filtered: [VocabularySense] {
        let result = model.items.filter { (topic == nil || $0.explanation.topics.contains(topic ?? "")) && (!favorites || $0.entry.favorite) && $0.matches(search) }
        return alphabetical ? result.sorted { $0.entry.lemma.localizedStandardCompare($1.entry.lemma) == .orderedAscending } : result
    }

    var body: some View {
        let rows = filtered
        let current = rows.first { $0.id == selected } ?? rows.first
        HSplitView {
            VStack(spacing: 8) {
                if let topic {
                    Button { self.topic = nil } label: {
                        Label(topic, systemImage: "xmark.circle.fill").lineLimit(1)
                    }.help("Bỏ lọc chủ đề")
                }
                TextField("Tìm từ, nghĩa hoặc chủ đề", text: $search)
                HStack {
                    Toggle("Yêu thích", isOn: $favorites).toggleStyle(.button)
                    Spacer()
                    Picker("Thứ tự", selection: $alphabetical) {
                        Text("Mới nhất").tag(false)
                        Text("A–Z").tag(true)
                    }.labelsHidden().fixedSize()
                }
                List(rows, selection: Binding(get: { current?.id }, set: { selected = $0 })) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(verbatim: item.entry.lemma).font(.headline)
                            if item.entry.favorite { Image(systemName: "star.fill").foregroundStyle(.orange) }
                        }
                        Text(verbatim: item.explanation.meaningVI).foregroundStyle(.secondary).lineLimit(2)
                    }.padding(.vertical, 5).tag(item.id)
                }.listStyle(.sidebar)
                Text("\(rows.count) nghĩa").font(.caption).foregroundStyle(.secondary)
            }.padding(12).frame(minWidth: 240, idealWidth: 270, maxWidth: 380)
            Group {
                if let failure = model.failure {
                    VStack {
                        Text(failure)
                        Button("Thử lại") { Task { await model.refresh() } }
                    }
                } else if let current {
                    detail(current).id(current.id)
                } else if model.loading {
                    ProgressView()
                } else if model.items.isEmpty {
                    ContentUnavailableView("Thư viện còn trống", systemImage: "books.vertical",
                        description: Text("Nhấn Lưu từ sau khi tra để xem lại nghĩa và câu gốc tại đây."))
                } else {
                    ContentUnavailableView("Không có từ phù hợp", systemImage: "magnifyingglass")
                }
            }.frame(minWidth: 400, maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minHeight: 450)
        .sheet(item: $editing) { item in
            SenseEditor(item: item, model: model)
        }
        .alert("Xóa nghĩa này và các câu gốc?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
               presenting: deleting) { item in
            Button("Xóa", role: .destructive) { Task { await model.delete(item) } }
            Button("Hủy", role: .cancel) {}
        } message: { item in Text(verbatim: item.entry.lemma + " · " + item.explanation.meaningVI) }
    }

    private func detail(_ item: VocabularySense) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(verbatim: item.entry.lemma).font(.largeTitle.bold())
                    Spacer()
                    Button { Task { await model.toggle(item.entry) } } label: {
                        Image(systemName: item.entry.favorite ? "star.fill" : "star")
                    }.accessibilityLabel(item.entry.favorite ? "Bỏ yêu thích" : "Yêu thích")
                    Button {
                        selected = item.id
                        editing = item
                    } label: { Image(systemName: "pencil") }
                    .accessibilityLabel("Chỉnh sửa nghĩa").help("Chỉnh sửa nghĩa và ví dụ")
                    .keyboardShortcut("e")
                    Button { deleting = item } label: { Image(systemName: "trash") }.accessibilityLabel("Xóa nghĩa")
                }
                Text(verbatim: item.explanation.meaningVI).font(.title2.bold()).foregroundStyle(.teal)
                if !item.explanation.collocations.isEmpty {
                    Text(item.explanation.collocations.joined(separator: " · ")).textSelection(.enabled)
                }
                if let state = item.review {
                    ReviewHistoryView(model: model, state: state)
                }
                ExplanationDetails(entry: item.explanation)
                Divider()
                Text("Nguồn đã lưu").font(.headline)
                ForEach(item.contexts) { source in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: source.sentence ?? source.selectedText)
                        Text("\(source.application) · \(source.capturedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundStyle(.secondary)
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
                }
            }.padding(24).textSelection(.enabled)
        }
    }
}

private struct ReviewHistoryView: View {
    let model: LibraryViewModel
    let state: ReviewState
    @State private var expanded = false
    @State private var events: [ReviewEvent]?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Lịch ôn · " + state.due.formatted(date: .abbreviated, time: .shortened), systemImage: "calendar")
                .font(.headline)
            DisclosureGroup("Lịch sử · \(state.count) lượt", isExpanded: $expanded) {
                LazyVStack(spacing: 10) {
                    if let events {
                        ForEach(events) { event in
                            HStack {
                                Text(event.date.formatted(date: .abbreviated, time: .shortened))
                                Spacer()
                                Text(event.rating.title).foregroundStyle(event.rating.color)
                            }
                        }
                    } else if failed {
                        Button("Thử tải lại") { Task { await load() } }
                    } else {
                        ProgressView().controlSize(.small)
                    }
                }.padding(.top, 8)
            }.task(id: expanded) {
                if expanded { await load() }
            }
        }.padding(14).background(.teal.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private func load() async {
        failed = false
        do { events = try await model.history(state.senseID) }
        catch { failed = true }
    }
}
