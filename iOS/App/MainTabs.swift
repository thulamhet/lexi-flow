import SwiftUI
import WidgetKit

enum MobileTab { case home, library, review, statistics, settings }

struct MainTabs: View {
    let model: LibraryViewModel
    let cloud: CloudSyncStatus
    @Binding var tab: MobileTab
    @AppStorage("dailyNewWordTarget") private var target = DailyGoal.standard
    @State private var settings = false

    var body: some View {
        TabView(selection: $tab) {
            HomeView(model: model, target: target, tab: $tab)
                .tabItem { Label("Trang chủ", systemImage: "house") }.tag(MobileTab.home)
            LibraryView(model: model, cloud: cloud)
                .tabItem { Label("Thư viện", systemImage: "books.vertical") }.tag(MobileTab.library)
            ReviewView(model: model)
                .tabItem { Label("Ôn tập", systemImage: "rectangle.stack") }.tag(MobileTab.review)
            StatisticsView(model: model)
                .tabItem { Label("Thống kê", systemImage: "chart.bar") }.tag(MobileTab.statistics)
            NavigationStack {
                Form {
                    Section {
                        Stepper("Học \(target) từ mới mỗi ngày", value: $target, in: DailyGoal.limits)
                        PracticeTargets()
                    } header: { Text("Mục tiêu trên iPhone") } footer: {
                        Text("Từ mới được tính khi bạn chấm thẻ lần đầu. Ôn một thẻ bất kỳ mỗi ngày để duy trì chuỗi.")
                    }
                    ReminderSection()
                    Section("Tra từ khi đọc sách") {
                        if #available(iOS 18.4, *) {
                            DisclosureGroup("Dịch ngay trong Sách") {
                                Text("Trong Cài đặt của iPhone, mở Ứng dụng → Ứng dụng mặc định → Dịch thuật rồi chọn LexiFlow.")
                                Text("Trong Sách, chọn một từ hoặc cụm từ tiếng Anh rồi chạm Dịch. Nếu chưa thấy nút Dịch, chạm mũi tên trên menu.")
                                Text("Nhấn Save để lưu tất cả nghĩa hoặc chạm + để chọn một nghĩa. Khi bật iCloud, các từ đã lưu sẽ tự đồng bộ theo lịch của hệ thống.")
                                Text("Lựa chọn này áp dụng cho các ứng dụng dùng nút Dịch của iOS. Từ điển Anh–Việt hoạt động ngoại tuyến và chỉ tra từ hoặc cụm từ.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        DisclosureGroup("Chạm vào mặt sau iPhone") {
                            Text("1. Mở Phím tắt, nhấn + và tìm LexiFlow. Thêm tác vụ “Tra từ đã sao chép” rồi lưu phím tắt.")
                            Text("2. Vào Cài đặt → Trợ năng → Cảm ứng → Chạm vào mặt sau → Chạm hai lần. Chọn phím tắt vừa lưu.")
                            Text("3. Trong Sách, chọn một từ hoặc cụm từ tiếng Anh, nhấn Sao chép rồi gõ hai lần vào mặt sau iPhone. Cho phép dán nếu được hỏi.")
                        }
                    }
                    Button { settings = true } label: {
                        Label("Đồng bộ iCloud", systemImage: "icloud")
                    }
                }
                .navigationTitle("Cài đặt")
                .sheet(isPresented: $settings) { CloudSettingsView(cloud: cloud) }
            }
            .tabItem { Label("Cài đặt", systemImage: "gearshape") }.tag(MobileTab.settings)
        }
        .onChange(of: model.savedRevision, initial: true) {
            guard model.savedRevision > 0, let file = ReviewSnapshot.file else { return }
            let now = Date()
            let queue = GetDueReviews(model.items, at: now)
            let upcoming = model.items.filter { ($0.review?.due ?? now) > now }
            let candidates = (queue.due + queue.fresh + upcoming).map {
                ReviewSnapshot.Word(lemma: $0.entry.lemma, meaning: $0.explanation.meaningVI,
                                    phonetic: $0.explanation.phonetic)
            }
            let snapshot = ReviewSnapshot(model.items.map { $0.review?.due }, candidates: candidates)
            do {
                let data = try JSONEncoder().encode(snapshot)
                guard data != (try? Data(contentsOf: file)) else { return }
                try data.write(to: file, options: .atomic)
                WidgetCenter.shared.reloadTimelines(ofKind: ReviewSnapshot.kind)
            } catch {
                print("Widget update failed: \(error)")
            }
        }
    }
}
