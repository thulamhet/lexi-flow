import SwiftUI

struct WritingPracticeView: View {
    let model: LibraryViewModel
    let retry: Bool
    @State private var cards: [VocabularySense]
    @State private var session = UUID()
    @State private var index = 0
    @State private var score = 0
    @State private var answer = ""
    @State private var result: Bool?
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss

    init(model: LibraryViewModel, cards: [VocabularySense], retry: Bool) {
        self.model = model
        self.retry = retry
        _cards = State(initialValue: cards)
    }

    var body: some View {
        VStack {
            HStack {
                Text(retry ? "Luyện lại lỗi sai" : "Luyện viết").font(.title2.bold())
                Spacer()
                Button("Đóng") { dismiss() }.keyboardShortcut(.cancelAction)
            }.padding()
            Divider()
            ScrollView {
                VStack(spacing: 18) {
                    if let error = model.learningFailure { Text(error).foregroundStyle(.red) }
                    if cards.indices.contains(index) {
                        let card = cards[index]
                        Text("Câu \(index + 1)/\(cards.count)").foregroundStyle(.secondary)
                        ProgressView(value: Double(index + 1), total: Double(cards.count))
                        Text(card.explanation.meaningVI).font(.title.bold()).multilineTextAlignment(.center)
                        Text("\(card.explanation.partOfSpeech) · \(card.entry.lemma.prefix(1))… · \(card.entry.lemma.count) ký tự")
                            .foregroundStyle(.secondary)
                        TextField("Nhập từ tiếng Anh", text: $answer)
                            .textFieldStyle(.roundedBorder).controlSize(.large)
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            #endif
                            .focused($focused).disabled(result != nil)
                            .onSubmit { check(card) }
                            .onAppear { focused = true }
                        if let result {
                            Label(result ? "Chính xác" : "Đáp án đã lưu", systemImage: result ? "checkmark.circle" : "xmark.circle")
                                .foregroundStyle(result ? Color.teal : Color.orange)
                            Text(card.entry.lemma).font(.title2.bold())
                            Text(card.explanation.phonetic).foregroundStyle(.secondary)
                            Button(index + 1 == cards.count ? "Xem kết quả" : "Câu tiếp theo") {
                                index += 1
                                answer = ""
                                self.result = nil
                                focused = true
                            }.buttonStyle(.borderedProminent).controlSize(.large)
                        } else {
                            Button("Kiểm tra") { check(card) }
                                .buttonStyle(.borderedProminent).controlSize(.large)
                                .disabled(SaveVocabulary.key(answer).isEmpty)
                        }
                    } else {
                        Text("\(score)/\(cards.count) câu đúng").font(.largeTitle.bold())
                        Button("Hoàn thành") { dismiss() }.buttonStyle(.borderedProminent)
                    }
                }.frame(maxWidth: 480).padding(20)
            }
        }
        #if os(macOS)
        .frame(width: 520, height: 480)
        #endif
    }

    private func check(_ card: VocabularySense) {
        guard result == nil, !SaveVocabulary.key(answer).isEmpty else { return }
        let correct = SaveVocabulary.key(answer) == SaveVocabulary.key(card.entry.lemma)
        result = correct
        if correct { score += 1 }
        focused = false
        model.record(LearningAttempt(senseID: card.id, kind: retry ? .retry : .writing, correct: correct,
                                     response: answer, expected: card.entry.lemma, session: session))
    }
}
