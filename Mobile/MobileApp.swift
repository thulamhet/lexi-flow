import SwiftUI

@main struct MobileApp: App {
    @State private var observer: LibraryObserver?
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Group {
                if let observer {
                    MobileLibrary(model: observer.library, cloud: observer.cloud)
                        .task { await observer.library.refresh() }
                } else {
                    ViewThatFits(in: .vertical) {
                        welcome
                        ScrollView { welcome }
                    }
                    .onAppear {
                        if UserDefaults.standard.object(forKey: LibrarySync.preference) != nil {
                            start(UserDefaults.standard.bool(forKey: LibrarySync.preference))
                        }
                    }
                }
            }
            .tint(Color(red: 0.04, green: 0.48, blue: 0.46))
            .onChange(of: phase) {
                if phase == .active, let observer {
                    Task { await observer.library.refreshAfterImport() }
                }
            }
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 22) {
            Image(systemName: "books.vertical.fill").font(.system(size: 54)).foregroundStyle(.teal)
            Text("LexiFlow").font(.largeTitle.bold())
            Text("Mang thư viện từ vựng trên Mac theo bạn.").font(.title2.bold())
            Text("iCloud đồng bộ từ, câu nguồn, tên ứng dụng và lịch sử ôn trên các thiết bị cùng tài khoản Apple. Khi bạn xóa một nghĩa, nghĩa đó cũng bị xóa trên các thiết bị khác.")
                .foregroundStyle(.secondary)
            Button { start(true) } label: {
                Label("Dùng iCloud", systemImage: "icloud").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).controlSize(.large)
            Button("Chỉ lưu trên iPhone") { start(false) }.frame(maxWidth: .infinity)
        }
        .padding(28)
    }

    private func start(_ sync: Bool) {
        UserDefaults.standard.set(sync, forKey: LibrarySync.preference)
        observer = LibraryObserver(library: LibraryViewModel(repository: LocalVocabulary()), cloud: CloudSyncStatus())
    }
}

struct MobileLibrary: View {
    let model: LibraryViewModel
    let cloud: CloudSyncStatus
    @State private var query = ""
    @State private var favorites = false
    @State private var settings = false

    private var results: [VocabularySense] {
        model.items.filter { (!favorites || $0.entry.favorite) && $0.matches(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("Bộ lọc", selection: $favorites) {
                    Text("Tất cả").tag(false)
                    Text("Yêu thích").tag(true)
                }.pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                if let failure = model.failure { Text(failure).foregroundStyle(.red) }
                if model.loading && model.items.isEmpty {
                    ProgressView().frame(maxWidth: .infinity)
                } else if results.isEmpty {
                    ContentUnavailableView(model.items.isEmpty ? "Thư viện trống" : "Không có kết quả",
                        systemImage: "books.vertical",
                        description: Text(model.items.isEmpty ? "Thêm từ mới hoặc kiểm tra đồng bộ iCloud." : "Thử đổi từ khóa hoặc bộ lọc."))
                        .listRowBackground(Color.clear)
                } else {
                    Section("\(results.count) nghĩa") {
                        ForEach(results) { item in
                            NavigationLink(value: item.id) {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text(item.entry.lemma).font(.headline)
                                        Text(item.explanation.partOfSpeech).font(.caption).foregroundStyle(.secondary)
                                        if item.entry.favorite { Image(systemName: "star.fill").foregroundStyle(.orange) }
                                    }
                                    Text(item.explanation.meaningVI).foregroundStyle(.secondary).lineLimit(2)
                                }.padding(.vertical, 4)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Thư viện")
            .searchable(text: $query, prompt: "Tìm từ, nghĩa hoặc câu nguồn")
            .refreshable { await model.refreshAfterImport() }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("iCloud", systemImage: LibrarySync.enabled ? "icloud" : "icloud.slash") { settings = true }
                }
            }
            .sheet(isPresented: $settings) { CloudSettings(cloud: cloud) }
            .navigationDestination(for: UUID.self) { id in
                if let item = model.items.first(where: { $0.id == id }) {
                    List {
                        Section(item.explanation.partOfSpeech) {
                            Text(item.explanation.meaningVI).font(.title3.bold())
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
                        Section("Nguồn") {
                            ForEach(item.contexts) { context in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(context.sentence ?? context.selectedText)
                                    Text(context.application).font(.caption).foregroundStyle(.secondary)
                                }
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
        }
    }
}

struct CloudSettings: View {
    let cloud: CloudSyncStatus
    @AppStorage(LibrarySync.preference) private var sync = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Đồng bộ iCloud", isOn: $sync)
                    if sync != LibrarySync.enabled {
                        Text("Đóng hẳn và mở lại LexiFlow để áp dụng.").foregroundStyle(.orange)
                    }
                } footer: {
                    Text("Từ vựng, câu nguồn và lịch sử ôn được đồng bộ với Mac. Thao tác xóa cũng được đồng bộ.")
                }
                Section("Tài khoản Apple") {
                    Text(cloud.checking ? "Đang kiểm tra…" : cloud.account)
                    Button("Kiểm tra tài khoản") { Task { await cloud.checkAccount() } }.disabled(cloud.checking)
                }
                if LibrarySync.enabled {
                    Section("Trên iPhone này") {
                        Text(cloud.status)
                        LabeledContent("Tải lên", value: cloud.lastExport?.formatted() ?? "Chưa có")
                        LabeledContent("Tải về", value: cloud.lastImport?.formatted() ?? "Chưa có")
                        ForEach(cloud.errors, id: \.self) { Text($0).foregroundStyle(.red) }
                    }
                }
            }
            .navigationTitle("iCloud")
            .toolbar { Button("Xong") { dismiss() } }
            .task { await cloud.checkAccount() }
        }
    }
}
