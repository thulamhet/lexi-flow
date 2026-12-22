import SwiftUI

struct WorkspaceSettings: View {
    @AppStorage("dailyNewWordTarget") private var target = DailyGoal.standard
    @Bindable var model: AppCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Cài đặt").font(.largeTitle.bold()).padding([.top, .horizontal], 30)
            Form {
                Section("Mục tiêu hằng ngày") {
                    Stepper("Học \(target) từ mới mỗi ngày", value: $target, in: DailyGoal.limits)
                    Text("Mỗi từ được tính khi bạn chấm thẻ lần đầu. Nhiều nghĩa của cùng một từ chỉ tính một lần.")
                    Text("Chấm ít nhất một thẻ mỗi ngày để giữ chuỗi, kể cả khi chỉ ôn từ cũ.")
                        .foregroundStyle(.secondary)
                }
                Section("Tra từ trong ứng dụng khác") {
                    LabeledContent("Quyền Trợ năng") {
                        if model.trusted {
                            Label("Đã cấp", systemImage: "checkmark.circle.fill").foregroundStyle(.teal)
                        } else {
                            Button("Cấp quyền…") { model.request() }
                        }
                    }
                    Toggle("Nhấp đúp để tra từ", isOn: $model.enabled)
                    Text("Để tra cả cụm, giữ phím ⌥ khi thả chuột sau khi bôi đen.").foregroundStyle(.secondary)
                    Toggle("Dùng bảng nhớ tạm khi không đọc được vùng chọn", isOn: $model.fallback)
                    Text("Chỉ bật trong phiên này. LexiFlow mô phỏng thao tác sao chép và có thể không khôi phục được toàn bộ nội dung cũ.")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Section("Từ điển, AI và ngoại lệ") {
                    LookupOptions(model: model)
                }
            }.formStyle(.grouped)
        }.onAppear { model.refresh() }
    }
}
