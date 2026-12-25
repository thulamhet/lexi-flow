import SwiftUI

struct QuizView: View {
    let model: LibraryViewModel
    let limit: Int

    init(model: LibraryViewModel, direction: VocabularyQuiz.Direction = .english, limit: Int = 10) {
        self.model = model
        self.limit = limit
        _direction = State(initialValue: direction)
    }

    private var items: [VocabularySense] { model.items }
    @State private var session = UUID()
    @Environment(\.dismiss) private var dismiss
    @State private var direction = VocabularyQuiz.Direction.english
    @State private var round: VocabularyQuiz?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Trắc nghiệm").font(.title2.bold())
                Spacer()
                Button("Đóng") { dismiss() }.keyboardShortcut(.cancelAction)
            }.padding()
            Divider()
            if let error = model.learningFailure { Text(error).foregroundStyle(.red) }
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let round, let question = round.current {
                        questionView(round, question)
                    } else if let round, !round.questions.isEmpty {
                        results(round)
                    } else {
                        setup
                    }
                }
                .frame(maxWidth: 520, alignment: .leading)
                .padding(20)
            }
            .id(round?.index)
        }
        #if os(macOS)
        .frame(width: 540, height: 540)
        #endif
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("Chọn chiều luyện tập", systemImage: "arrow.left.arrow.right").font(.headline)
            Picker("Chiều luyện tập", selection: $direction) {
                ForEach(VocabularyQuiz.Direction.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .labelsHidden().pickerStyle(.segmented)
            .onChange(of: direction) { round = nil }
            Text("Tối đa \(limit) câu từ thư viện. Ưu tiên từ đang học lại, đến hạn và từ khó.")
            Text("Kết quả không thay đổi lịch ôn.").foregroundStyle(.secondary)
            if round != nil || items.count < 4 {
                Label("Cần ít nhất 4 đáp án khác nhau. Hãy thêm từ hoặc đổi chiều luyện tập.",
                      systemImage: "books.vertical").foregroundStyle(.secondary)
            }
            Button { start() } label: {
                Text("Bắt đầu").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).controlSize(.large).disabled(items.count < 4)
        }
    }

    @ViewBuilder private func questionView(_ quiz: VocabularyQuiz, _ question: VocabularyQuiz.Question) -> some View {
        HStack {
            Text("Câu \(quiz.index + 1)/\(quiz.questions.count)").bold()
            Spacer()
            Text(direction.rawValue).foregroundStyle(.secondary)
        }
        ProgressView(value: Double(quiz.index + 1), total: Double(quiz.questions.count))
        Text(question.prompt).font(.title.bold()).fixedSize(horizontal: false, vertical: true)
        ForEach(question.choices, id: \.self) { choice in
            let correct = quiz.selected != nil && choice == question.answer
            let incorrect = quiz.selected == choice && !correct
            let color: Color = correct ? .green : incorrect ? .red : .secondary
            Button {
                guard round?.current?.id == question.id, round?.selected == nil else { return }
                round?.choose(choice)
                model.record(LearningAttempt(senseID: question.id, kind: .quiz, correct: choice == question.answer,
                                             response: choice, expected: question.answer, session: session))
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: correct ? "checkmark.circle.fill" : incorrect ? "xmark.circle.fill" : "circle")
                        .foregroundStyle(color).accessibilityHidden(true)
                    Text(choice).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(13)
                .background(color.opacity(correct || incorrect ? 0.15 : 0.08), in: RoundedRectangle(cornerRadius: 12))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(choice)
            .disabled(quiz.selected != nil)
        }
        if let selected = quiz.selected {
            Text(selected == question.answer ? "Chính xác!" : "Đáp án đúng · \(question.answer)")
                .font(.headline)
            Button { round?.advance() } label: {
                Text(quiz.index + 1 == quiz.questions.count ? "Xem kết quả" : "Câu tiếp theo")
                    .frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).controlSize(.large)
        }
    }

    @ViewBuilder private func results(_ quiz: VocabularyQuiz) -> some View {
        Text("\(quiz.score)/\(quiz.questions.count) câu đúng").font(.largeTitle.bold())
        if quiz.mistakes.isEmpty {
            Label("Bạn đã trả lời đúng tất cả!", systemImage: "checkmark.seal.fill")
        } else {
            Text("Xem lại câu sai").font(.headline)
            ForEach(quiz.mistakes) { question in
                VStack(alignment: .leading, spacing: 4) {
                    Text(question.prompt).bold()
                    Text(question.answer).foregroundStyle(.secondary)
                }
                Divider()
            }
        }
        HStack {
            Button("Đổi chiều") {
                direction = direction == .english ? .vietnamese : .english
                round = nil
            }.buttonStyle(.bordered)
            Spacer()
            Button("Làm lượt mới", action: start).buttonStyle(.borderedProminent)
        }.controlSize(.large)
    }

    private func start() {
        session = UUID()
        round = VocabularyQuiz(items: items, direction: direction, limit: limit)
    }
}
