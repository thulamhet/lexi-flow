import SwiftUI

extension ReviewRating {
    var title: String {
        switch self {
        case .again: "Quên"
        case .hard: "Khó"
        case .good: "Nhớ"
        case .easy: "Dễ"
        }
    }

    var color: Color {
        switch self {
        case .again: .red
        case .hard: .orange
        case .good: .teal
        case .easy: .blue
        }
    }
}

struct DailyReviewView: View {
    let model: LibraryViewModel
    let queue: GetDueReviews
    @State private var active: UUID?
    @State private var failure: String?

    var body: some View {
        let current = queue.due.first { $0.id == active } ?? queue.fresh.first { $0.id == active }
            ?? queue.due.first ?? queue.fresh.first
        VStack(spacing: 20) {
            HStack {
                Label("\(queue.due.count) đến hạn", systemImage: "clock")
                Label("\(queue.fresh.count) mới", systemImage: "sparkles")
                Spacer()
                Text("FSRS-6  ·  90%").foregroundStyle(.secondary)
            }
            if let card = current {
                ReviewCard(card: card, scheduler: model.scheduler, onRate: { rating in
                    Task {
                        do {
                            try await model.rate(card, rating)
                            active = nil
                        } catch {
                            failure = "Chưa ghi được đánh giá. Hãy kiểm tra thẻ hiện tại và thử lại."
                        }
                    }
                }).id(card.id).disabled(model.reviewing)
                    .onAppear { active = card.id }
            } else if let next = queue.next {
                ContentUnavailableView("Đã ôn hết thẻ đến hạn", systemImage: "checkmark.circle",
                    description: Text("Lần ôn tiếp theo · " + next.formatted(date: .abbreviated, time: .shortened)))
            } else {
                ContentUnavailableView("Chưa có thẻ", systemImage: "rectangle.stack",
                    description: Text("Lưu một nghĩa trong bảng tra để bắt đầu ôn."))
            }
        }.alert("Không thể cập nhật lịch ôn", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("Đóng", role: .cancel) {}
        } message: { Text(failure ?? "") }
    }
}

private struct ReviewCard: View {
    let card: VocabularySense
    let scheduler: any ReviewScheduler
    let onRate: (ReviewRating) -> Void
    @State private var revealed = false

    var body: some View {
        let now = Date()
        VStack(spacing: 18) {
            Text(card.review == nil ? "THẺ MỚI" : "ĐẾN HẠN").font(.caption.bold()).tracking(1.4).foregroundStyle(.teal)
            Text(verbatim: card.entry.lemma).font(.system(size: 32, weight: .bold, design: .rounded))
            if let sentence = card.contexts.first?.sentence {
                Text(verbatim: sentence).font(.title3).foregroundStyle(.secondary)
            } else if !card.explanation.example.isEmpty {
                Text(verbatim: card.explanation.example).font(.title3).foregroundStyle(.secondary)
            }
            if revealed {
                Divider()
                Text(verbatim: card.explanation.meaningVI).font(.title2.bold()).foregroundStyle(.teal)
                if !card.explanation.definitionEN.isEmpty { Text(verbatim: card.explanation.definitionEN) }
            }
        }.multilineTextAlignment(.center).padding(32)
            .frame(maxWidth: .infinity, minHeight: 240).surface()
        if revealed {
            HStack(spacing: 12) {
                ForEach(ReviewRating.allCases, id: \.self) { rating in
                    let preview = try? scheduler.schedule(card.id, previous: card.review, rating: rating, at: now)
                    Button { onRate(rating) } label: {
                        VStack(spacing: 6) {
                            Text("\(rating.rawValue) · \(rating.title)").bold()
                            Text(preview.map { interval($0.due.timeIntervalSince(now)) } ?? "Không khả dụng").font(.callout)
                        }.padding(.vertical, 12).frame(maxWidth: .infinity)
                            .background(rating.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(preview == nil)
                        .keyboardShortcut(KeyEquivalent(Character(String(rating.rawValue))), modifiers: [])
                }
            }
            Text("Chọn mức độ ghi nhớ bằng phím 1–4. Thời gian bên dưới là khoảng ôn tiếp theo.")
                .foregroundStyle(.secondary)
        } else {
            Button("Xem nghĩa") { revealed = true }.keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent).controlSize(.large)
        }
    }

    private func interval(_ seconds: TimeInterval) -> String {
        if seconds >= 86400 { return "\(Int(seconds / 86400)) ngày" }
        let extra = Int(seconds) % 60
        return "\(Int(seconds / 60)) phút" + (extra == 0 ? "" : " \(extra) giây")
    }
}
