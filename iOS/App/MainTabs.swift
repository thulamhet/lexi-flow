import SwiftUI

enum MobileTab { case home, library, review, statistics, settings }

struct MainTabs: View {
    let model: LibraryViewModel
    let cloud: CloudSyncStatus
    @State private var tab = MobileTab.home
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
                    } header: { Text("Mục tiêu trên iPhone") } footer: {
                        Text("Từ mới được tính khi bạn chấm thẻ lần đầu. Ôn một thẻ bất kỳ mỗi ngày để duy trì chuỗi.")
                    }
                    ReminderSection()
                    Button { settings = true } label: {
                        Label("Đồng bộ iCloud", systemImage: "icloud")
                    }
                }
                .navigationTitle("Cài đặt")
                .sheet(isPresented: $settings) { CloudSettingsView(cloud: cloud) }
            }
            .tabItem { Label("Cài đặt", systemImage: "gearshape") }.tag(MobileTab.settings)
        }
    }
}
