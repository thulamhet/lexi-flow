import SwiftUI

struct CollocationView: View {
    let model: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var personal = false
    @State private var round: CollocationPractice?
    @State private var response = ""
    @State private var speaker = Pronunciation()
    @State private var saving: String?
    @State private var failure: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Học cụm từ").font(.title2.bold())
                Spacer()
                if round != nil {
                    Button("Danh sách") {
                        speaker.stop()
                        round = nil
                    }
                }
                Button("Đóng") { dismiss() }.keyboardShortcut(.cancelAction)
            }.padding()
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let failure { Text(failure).foregroundStyle(.red) }
                    if let round, let question = round.current {
                        exercise(round, question)
                    } else if let round {
                        results(round)
                    } else {
                        library
                    }
                }.frame(maxWidth: 520, alignment: .leading).padding()
            }
            .id(round?.index)
        }
        .onDisappear { speaker.stop() }
        #if os(macOS)
        .frame(width: 540, height: 580)
        #endif
    }

    @ViewBuilder private var library: some View {
        let cards = personal ? Collocation.personal(model.items) : Collocation.examples
        let saved = Set(model.items.map { Collocation.key($0.entry.lemma) })
        Picker("Nguồn cụm từ", selection: $personal) {
            Text("Mẫu").tag(false)
            Text("Của tôi").tag(true)
        }.pickerStyle(.segmented).labelsHidden()
        if cards.isEmpty {
            ContentUnavailableView("Chưa có cụm từ", systemImage: "text.book.closed",
                description: Text("Lưu cụm từ mẫu hoặc mở một từ trong thư viện và chọn Sửa nghĩa để thêm cụm từ."))
        } else {
            Text("\(cards.count) cụm từ · Tối đa 10 câu mỗi lượt").foregroundStyle(.secondary)
            if cards.contains(where: { !$0.alternatives.isEmpty }) {
                action("Chọn động từ") { start(cards, mode: .verb) }
            }
            action("Điền cả cụm") { start(cards, mode: .phrase) }
            ForEach(cards) { card in
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(card.phrase).font(.headline)
                        Spacer()
                        listen(card)
                    }
                    Text(card.hint)
                    if !card.example.isEmpty {
                        Text(card.example).foregroundStyle(.secondary)
                    }
                    if !personal {
                        let exists = saved.contains(card.id)
                        Button(exists ? "Đã có trong thư viện" : "Lưu cụm từ",
                               systemImage: exists ? "checkmark" : "plus.circle") {
                            save(card)
                        }.disabled(exists || saving != nil)
                    }
                }
            }
        }
    }

    @ViewBuilder private func exercise(_ quiz: CollocationPractice, _ q: CollocationPractice.Question) -> some View {
        HStack {
            Text("Câu \(quiz.index + 1)/\(quiz.questions.count)").bold()
            Spacer()
            Text(quiz.mode.rawValue).foregroundStyle(.secondary)
        }
        ProgressView(value: Double(quiz.index + 1), total: Double(quiz.questions.count))
        Text(q.item.hint).foregroundStyle(.secondary)
        if !q.prompt.isEmpty {
            Text(q.prompt).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
        }
        if quiz.mode == .verb {
            ForEach(q.choices, id: \.self) { choice in
                let solved = quiz.correct != nil && choice == q.answer
                let wrong = quiz.correct == false && choice == response
                Button {
                    guard round?.current?.item.id == q.item.id, round?.correct == nil else { return }
                    response = choice
                    round?.check(choice)
                } label: {
                    HStack {
                        Image(systemName: solved ? "checkmark.circle.fill" : wrong ? "xmark.circle.fill" : "circle")
                            .foregroundStyle(solved ? Color.teal : wrong ? .orange : .secondary)
                        Text(choice)
                        Spacer()
                    }.padding(12).background(.quaternary, in: RoundedRectangle(cornerRadius: 12)).contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(quiz.correct != nil)
            }
        } else {
            Text(q.item.pattern).font(.body.monospaced()).foregroundStyle(.secondary)
            TextField("Nhập cả cụm từ", text: $response)
                .textFieldStyle(.roundedBorder).controlSize(.large).autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .focused($focused).disabled(quiz.correct != nil)
                .onSubmit(check).onAppear { focused = true }
            if quiz.correct == nil {
                action("Kiểm tra", run: check).disabled(Collocation.key(response).isEmpty)
            }
        }
        if let correct = quiz.correct {
            Label(correct ? "Chính xác!" : "Cụm từ cần nhớ", systemImage: correct ? "checkmark.circle" : "xmark.circle")
                .foregroundStyle(correct ? Color.teal : .orange)
            HStack {
                Text(q.item.phrase).font(.title3.bold())
                Spacer()
                listen(q.item)
            }
            if !q.item.example.isEmpty { Text(q.item.example) }
            action(quiz.index + 1 == quiz.questions.count ? "Xem kết quả" : "Câu tiếp theo") {
                speaker.stop()
                response = ""
                round?.advance()
            }
        }
    }

    @ViewBuilder private func results(_ quiz: CollocationPractice) -> some View {
        Text("\(quiz.questions.count - quiz.missed.count)/\(quiz.questions.count) câu đúng").font(.largeTitle.bold())
        if !quiz.missed.isEmpty {
            action("Luyện lại câu sai") { start(quiz.missed, mode: quiz.mode) }
            ForEach(quiz.missed) { item in
                Text(item.phrase).bold()
                Text(item.hint).foregroundStyle(.secondary)
                Divider()
            }
        }
        action("Làm lượt mới") {
            start(personal ? Collocation.personal(model.items) : Collocation.examples, mode: quiz.mode)
        }
    }

    private func action(_ title: String, run: @escaping () -> Void) -> some View {
        Button(action: run) { Text(title).frame(maxWidth: .infinity) }
            .buttonStyle(.borderedProminent).controlSize(.large)
    }

    private func listen(_ card: Collocation) -> some View {
        Button("Nghe", systemImage: "speaker.wave.2") { speaker.play(card.phrase) }
            .labelStyle(.iconOnly).padding(4)
    }

    private func start(_ cards: [Collocation], mode: CollocationPractice.Mode) {
        speaker.stop()
        response = ""
        failure = nil
        let practice = CollocationPractice(cards, mode: mode)
        round = practice.questions.isEmpty ? nil : practice
    }

    private func check() {
        focused = false
        round?.check(response)
    }

    private func save(_ card: Collocation) {
        saving = card.id
        failure = nil
        Task {
            defer { saving = nil }
            do {
                let entry = DictionaryEntry(lemma: card.phrase, part: "phrase", ipa: "", meanings: [card.hint], definitions: [])
                let selection = CapturedText(text: card.phrase, source: "LexiFlow", method: .manual, sentence: card.example)
                try await model.saveDictionary(entry, meaning: card.hint, selection: selection)
            } catch {
                failure = "Không lưu được cụm từ. Hãy thử lại."
            }
        }
    }
}
