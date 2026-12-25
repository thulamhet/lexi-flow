import SwiftUI

struct StudySession {
    private(set) var cards: [VocabularySense]
    private(set) var index = 0
    private(set) var correct = 0
    private(set) var missed: [VocabularySense] = []

    init(_ cards: [VocabularySense]) {
        self.cards = cards
    }

    var current: VocabularySense? { cards.indices.contains(index) ? cards[index] : nil }

    func matches(_ answer: String) -> Bool {
        guard let current else { return false }
        return SaveVocabulary.key(answer) == SaveVocabulary.key(current.entry.lemma)
    }

    mutating func advance(remembered: Bool) {
        guard let current else { return }
        if remembered { correct += 1 } else { missed.append(current) }
        index += 1
    }
}

struct StudyView: View {
    let model: LibraryViewModel
    private var items: [VocabularySense] { model.items }
    @State private var sessionID = UUID()
    @State private var session = StudySession([])
    @State private var revealed = false
    @State private var answer = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 22) {
            if items.isEmpty {
                ContentUnavailableView("Chưa có thẻ", systemImage: "rectangle.stack",
                    description: Text("Lưu từ trong bảng tra để bắt đầu luyện tập."))
            } else if let card = session.current {
                HStack {
                    Text("Thẻ \(session.index + 1) / \(session.cards.count)").bold()
                    Spacer()
                    Text("Đúng trong phiên · \(session.correct)").foregroundStyle(.secondary)
                }
                ProgressView(value: Double(session.index), total: Double(session.cards.count)).tint(.teal)
                VStack(spacing: 20) {
                    Text("Nhập từ hoặc cụm từ tiếng Anh").foregroundStyle(.secondary)
                    Text(verbatim: card.explanation.meaningVI)
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                    TextField("Câu trả lời", text: $answer)
                        .textFieldStyle(.roundedBorder).frame(maxWidth: 360).focused($focused)
                        .disabled(revealed).onSubmit { revealed = true }
                    if revealed {
                        if let context = card.contexts.first?.sentence ?? (card.explanation.example.isEmpty ? nil : card.explanation.example) {
                            Text(verbatim: context).font(.title3).foregroundStyle(.secondary)
                        }
                        Divider()
                        Text(session.matches(answer) ? "Chính xác" : "Đáp án đã lưu").font(.headline)
                        Text(verbatim: card.entry.lemma)
                            .font(.title2.bold()).foregroundStyle(.teal)
                        if !card.explanation.definitionEN.isEmpty { Text(verbatim: card.explanation.definitionEN) }
                    }
                }.multilineTextAlignment(.center).padding(36)
                    .frame(maxWidth: .infinity, minHeight: 260).surface()
                HStack(spacing: 14) {
                    if !revealed {
                        Button("Kiểm tra") { revealed = true }
                            .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
                    } else {
                        Button("Tiếp tục") { advance(session.matches(answer)) }.keyboardShortcut(.defaultAction)
                    }
                }.controlSize(.large)
                Text("Luyện gõ đối chiếu với từ gốc đã lưu và không thay đổi lịch ôn FSRS.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 18) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 48)).foregroundStyle(.teal)
                    Text("Hoàn thành · \(session.correct)/\(session.cards.count) đúng").font(.title.bold())
                    if !session.missed.isEmpty {
                        Button("Ôn lại \(session.missed.count) thẻ chưa nhớ") { start(session.missed) }
                    }
                    Button("Phiên mới") { start(items) }.keyboardShortcut(.defaultAction)
                }.padding(50).frame(maxWidth: .infinity).surface()
            }
        }.onAppear { start(items) }
            .onChange(of: revealed) {
                guard revealed, let card = session.current else { return }
                model.record(LearningAttempt(senseID: card.id, kind: .writing, correct: session.matches(answer),
                                             response: answer, expected: card.entry.lemma, session: sessionID))
            }
            .onChange(of: items.isEmpty) { _, empty in if !empty { start(items) } }
    }

    private func start(_ cards: [VocabularySense]) {
        sessionID = UUID()
        session = StudySession(Array(cards.shuffled().prefix(10)))
        resetAnswer()
    }

    private func advance(_ remembered: Bool) {
        session.advance(remembered: remembered)
        resetAnswer()
    }

    private func resetAnswer() {
        revealed = false
        answer = ""
        focused = true
    }
}
