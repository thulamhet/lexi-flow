import SwiftUI

struct LibraryView: View {
    let model: LibraryViewModel
    let cloud: CloudSyncStatus
    @State private var query = ""
    @State private var favorites = false
    @State private var settings = false
    @State private var adding = false
    @State private var path = [UUID]()

    private var results: [VocabularySense] {
        model.items.filter { (!favorites || $0.entry.favorite) && $0.matches(query) }
    }

    var body: some View {
        let rows = results
        NavigationStack(path: $path) {
            List {
                Picker("Bộ lọc", selection: $favorites) {
                    Text("Tất cả").tag(false)
                    Text("Yêu thích").tag(true)
                }.pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                if let failure = model.failure { ErrorMessage(message: failure) }
                if model.loading && model.items.isEmpty {
                    ProgressView().frame(maxWidth: .infinity)
                } else if rows.isEmpty {
                    ContentUnavailableView(model.items.isEmpty ? "Thư viện trống" : "Không có kết quả",
                        systemImage: "books.vertical",
                        description: Text(model.items.isEmpty ? "Thêm từ mới hoặc kiểm tra đồng bộ iCloud." : "Thử đổi từ khóa hoặc bộ lọc."))
                        .listRowBackground(Color.clear)
                } else {
                    Section("\(Set(rows.map(\.entry.id)).count) từ · \(rows.count) nghĩa") {
                        ForEach(rows) { item in
                            NavigationLink(value: item.id) {
                                WordRowView(item: item)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Thư viện")
            .searchable(text: $query, prompt: "Tìm từ, nghĩa hoặc câu nguồn")
            .refreshable { await model.refreshAfterImport() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Thêm từ", systemImage: "plus") { adding = true }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("iCloud", systemImage: LibrarySync.enabled ? "icloud" : "icloud.slash") { settings = true }
                }
            }
            .sheet(isPresented: $adding) { WordFormView(model: model, item: nil) }
            .sheet(isPresented: $settings) { CloudSettingsView(cloud: cloud) }
            .navigationDestination(for: UUID.self) { id in
                WordDetailView(model: model, id: id, path: $path)
            }
        }
    }
}
