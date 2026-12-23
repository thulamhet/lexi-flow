import SwiftUI

struct OnboardingView: View {
    let start: (Bool) -> Void

    var body: some View {
        ViewThatFits(in: .vertical) {
            welcome
            ScrollView { welcome }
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
}
