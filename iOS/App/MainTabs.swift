import SwiftUI

struct MainTabs: View {
    let model: LibraryViewModel
    let cloud: CloudSyncStatus

    var body: some View {
        TabView {
            LibraryView(model: model, cloud: cloud)
                .tabItem { Label("Thư viện", systemImage: "books.vertical") }
            ReviewView(model: model)
                .tabItem { Label("Ôn tập", systemImage: "rectangle.stack") }
        }
    }
}
