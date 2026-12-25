import SwiftUI

struct MistakeNotebook: View {
    let model: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var filter = 1
    @State private var practicing = false
    @State private var limitToTop = false

    var body: some View {
        let history = model.learning
        let all = history.mistakes
        let active = all.filter { !$0.resolved }
        let filtered = filter == 0 ? all : all.filter { $0.resolved == (filter == 2) }
        let errors = Dictionary(grouping: history.attempts.filter { !$0.correct }, by: \.senseID)
        let cards = Dictionary(uniqueKeysWithValues: model.items.map { ($0.id, $0) })
        VStack(spacing: 12) {
            HStack {
                Text("Sổ tay lỗi sai").font(.title2.bold())
                Spacer()
                Button("Đóng") { dismiss() }.keyboardShortcut(.cancelAction)
            }.padding(.horizontal)
            Picker("Trạng thái", selection: $filter) {
                Text("Tất cả").tag(0)
                Text("Chưa nhớ").tag(1)
                Text("Đã khắc phục").tag(2)
            }.pickerStyle(.segmented).labelsHidden().padding(.horizontal)
            if let error = model.learningFailure { Text(error).foregroundStyle(.red) }
            List {
                Section {
                    LabeledContent("Lỗi trong 7 ngày", value: String(history.recentErrorCount(at: .now)))
                    LabeledContent("Đã khắc phục", value: all.isEmpty ? "0/0" :
                        "\(all.count - active.count)/\(all.count) · \((all.count - active.count) * 100 / all.count)%")
                    if !history.confusions.isEmpty {
                        DisclosureGroup("Đáp án hay nhầm") {
                            ForEach(history.confusions, id: \.pair) { item in
                                LabeledContent(item.pair, value: "\(item.count) lần")
                            }
                        }
                    }
                } footer: {
                    Text("Đúng 3 buổi liên tiếp để khắc phục. Sai lại sẽ bắt đầu lại từ 0.")
                }
                Section {
                    if filtered.isEmpty {
                        Text(all.isEmpty ? "Chưa ghi nhận lỗi sai." : "Không có từ trong nhóm này.")
                            .foregroundStyle(.secondary)
                    } else {
                        Toggle("10 từ hay sai nhất", isOn: $limitToTop)
                        ForEach(Array(filtered.prefix(limitToTop ? 10 : filtered.count))) { mistake in
                            if let card = cards[mistake.id] {
                                row(card, mistake, errors: errors[mistake.id] ?? [])
                            }
                        }
                    }
                }
            }
            if !active.isEmpty {
                Button { practicing = true } label: {
                    Text("Luyện lại lỗi sai").frame(maxWidth: .infinity)
                }.buttonStyle(.borderedProminent).controlSize(.large).padding(.horizontal)
            }
        }
        .padding(.vertical)
        .sheet(isPresented: $practicing) {
            WritingPracticeView(model: model, cards: active.compactMap { cards[$0.id] }, retry: true)
        }
        #if os(macOS)
        .frame(width: 550, height: 560)
        #endif
    }

    private func row(_ card: VocabularySense, _ mistake: LearningMistake, errors: [LearningAttempt]) -> some View {
        let last = mistake.last
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(card.entry.lemma).font(.headline)
                Spacer()
                Text("\(mistake.count) lần sai").foregroundStyle(.orange)
            }
            Text(card.explanation.meaningVI)
            if !last.response.isEmpty {
                Text("Bạn trả lời: \(last.response)").foregroundStyle(.secondary)
                Text("Đáp án: \(last.expected)")
            }
            HStack {
                Text(last.kind.title)
                Text(last.date, format: .dateTime.day().month().hour().minute().locale(Locale(identifier: "vi_VN")))
                Spacer()
                Text(mistake.resolved ? "Đã khắc phục" : "Đúng \(mistake.streak)/3 buổi")
            }.font(.caption).foregroundStyle(.secondary)
            if errors.count > 1 {
                DisclosureGroup("Lịch sử lỗi sai") {
                    ForEach(errors.reversed()) { error in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(error.kind.title).bold()
                            Text(error.date, format: .dateTime.day().month().year().hour().minute().locale(Locale(identifier: "vi_VN")))
                            if !error.expected.isEmpty {
                                Text("\(error.response) → \(error.expected)")
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
                    }
                }.font(.callout)
            }
        }.padding(.vertical, 6)
    }
}

private extension LearningAttempt.Kind {
    var title: String {
        switch self {
        case .flash: "Thẻ từ"
        case .quiz: "Trắc nghiệm"
        case .cloze: "Điền từ"
        case .writing: "Luyện viết"
        case .retry: "Luyện lại"
        }
    }
}
