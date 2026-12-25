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
    @AppStorage("reviewWithContext") private var useContext = true
    @State private var active: UUID?
    @State private var failure: String?

    var body: some View {
        let current = queue.due.first { $0.id == active } ?? queue.fresh.first { $0.id == active }
            ?? queue.due.first ?? queue.fresh.first
        VStack(spacing: 20) {
            HStack {
                Label("\(queue.due.count) đến hạn", systemImage: "clock")
                Label("\(queue.fresh.count) thẻ mới", systemImage: "sparkles")
                Spacer()
                Picker("Cách ôn", selection: $useContext) {
                    Text("Thẻ từ").tag(false)
                    Text("Điền từ").tag(true)
                }.labelsHidden().pickerStyle(.segmented).fixedSize()
                    .disabled(model.reviewing)
            }
            if let card = current {
                ReviewCard(model: model, card: card, useContext: useContext, scheduler: model.scheduler, onRate: { rating, linked in
                    Task {
                        do {
                            try await model.rate(card, rating, linkedAttempt: linked)
                            active = nil
                        } catch {
                            failure = "Chưa ghi được đánh giá. Hãy kiểm tra thẻ hiện tại và thử lại."
                        }
                    }
                }).id(useContext).id(card.id).disabled(model.reviewing)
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
    let model: LibraryViewModel
    let card: VocabularySense
    let useContext: Bool
    let scheduler: any ReviewScheduler
    let onRate: (ReviewRating, UUID?) -> Void
    @State private var linked: UUID?
    @State private var revealed = false

    var body: some View {
        let now = Date()
        let exercise = useContext ? ClozeExercise(contexts: card.contexts) : nil
        VStack(spacing: 18) {
            Text(card.review == nil ? "THẺ MỚI" : "ĐẾN HẠN").font(.caption.bold()).tracking(1.4).foregroundStyle(.teal)
            if let exercise {
                ClozePrompt(exercise: exercise, revealed: $revealed) { response in
                    let event = LearningAttempt(senseID: card.id, kind: .cloze, correct: exercise.matches(response),
                                                response: response, expected: exercise.answer)
                    linked = event.id
                    model.record(event)
                }
            } else {
                if useContext {
                    Label("Chưa có câu gốc phù hợp. Ôn bằng thẻ từ.", systemImage: "info.circle")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Text(verbatim: card.entry.lemma).font(.system(size: 32, weight: .bold, design: .rounded))
                if let sentence = card.contexts.first?.sentence {
                    Text(verbatim: sentence).font(.title3).foregroundStyle(.secondary)
                } else if !card.explanation.example.isEmpty {
                    Text(verbatim: card.explanation.example).font(.title3).foregroundStyle(.secondary)
                }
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
                    Button { onRate(rating, linked) } label: {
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
            Text("Chọn mức độ ghi nhớ bằng phím 1–4 để lưu lịch ôn FSRS.")
                .foregroundStyle(.secondary)
        } else if exercise == nil {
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

private struct ClozePrompt: View {
    let exercise: ClozeExercise
    @Binding var revealed: Bool
    let checked: (String) -> Void
    @State private var response = ""
    @FocusState private var focused: Bool

    private var empty: Bool {
        response.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        if revealed {
            if empty {
                Text("Đáp án").foregroundStyle(.secondary)
            } else if exercise.matches(response) {
                Label("Chính xác", systemImage: "checkmark.circle.fill").foregroundStyle(.teal)
            } else {
                Label("Bạn nhập “\(response)”. Câu gốc dùng", systemImage: "arrow.counterclockwise.circle")
                    .foregroundStyle(.secondary)
            }
            Text(verbatim: exercise.answer).font(.title.bold())
            Text(verbatim: exercise.sentence).font(.title3).lineSpacing(4)
        } else {
            Text(verbatim: exercise.prompt).font(.title2).lineSpacing(5)
            TextField("Điền từ hoặc cụm từ trong câu gốc", text: $response)
                .textFieldStyle(.roundedBorder).controlSize(.large)
                .frame(maxWidth: 380).focused($focused)
                .autocorrectionDisabled()
                .onSubmit { if !empty { checked(response); revealed = true } }
                .onAppear { focused = true }
            HStack(spacing: 16) {
                Button("Xem đáp án") {
                    response = ""
                    revealed = true
                }.buttonStyle(.link)
                Button("Kiểm tra") { checked(response); revealed = true }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .keyboardShortcut(.defaultAction).disabled(empty)
            }
        }
    }
}
