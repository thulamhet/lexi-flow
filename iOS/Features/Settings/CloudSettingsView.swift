import SwiftUI

struct CloudSettingsView: View {
    let cloud: CloudSyncStatus
    @AppStorage(LibrarySync.preference) private var sync = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Đồng bộ iCloud", isOn: $sync)
                    if sync != LibrarySync.enabled {
                        Text("Đóng hẳn và mở lại LexiFlow để áp dụng.").foregroundStyle(AppColors.warning)
                    }
                } footer: {
                    Text("Từ vựng, câu nguồn, lịch sử ôn và câu trả lời luyện tập được đồng bộ với Mac. Thao tác xóa cũng được đồng bộ.")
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
                        ForEach(cloud.errors, id: \.self) { ErrorMessage(message: $0) }
                    }
                }
            }
            .navigationTitle("iCloud")
            .toolbar { Button("Xong") { dismiss() } }
            .task { await cloud.checkAccount() }
        }
    }
}
