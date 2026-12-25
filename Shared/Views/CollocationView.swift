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

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var query = ""
    private var accent: Color { scheme == .dark ? .mint : Color(red: 0.02, green: 0.39, blue: 0.37) }
    private var surface: Color { scheme == .dark ? Color(white: 0.14) : .white }
    private var canvas: Color { scheme == .dark ? Color(white: 0.08) : Color(red: 0.95, green: 0.97, blue: 0.97) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if round != nil {
                    Button("Danh sách", systemImage: "chevron.backward") {
                        speaker.stop()
                        round = nil
                    }.labelStyle(.iconOnly).frame(minWidth: 36, minHeight: 44)
                }
                Text("Học cụm từ").font(.system(.title2, design: .rounded, weight: .bold))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.callout.bold())
                        .frame(width: 34, height: 34).background(.secondary.opacity(0.12), in: Circle())
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }.accessibilityLabel("Đóng").keyboardShortcut(.cancelAction)
            }.buttonStyle(.plain).padding(.horizontal, 18).padding(.vertical, 8)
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
                }.frame(maxWidth: 600, alignment: .leading).padding(.horizontal, 18).padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .id(round?.index)
        }
        .background(canvas)
        .tint(accent)
        .onDisappear { speaker.stop() }
        #if os(macOS)
        .frame(width: 620, height: 620)
        #endif
    }

    @ViewBuilder private var library: some View {
        let cards = personal ? Collocation.personal(model.items) : Collocation.examples
        let saved = Set(model.items.map { Collocation.key($0.entry.lemma) })
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let visible = cards.filter { term.isEmpty || $0.phrase.localizedStandardContains(term) || $0.hint.localizedStandardContains(term) }
        Picker("Nguồn cụm từ", selection: $personal) {
            Text("Mẫu").tag(false)
            Text("Của tôi").tag(true)
        }.pickerStyle(.segmented).labelsHidden()
            .onChange(of: personal) { query = ""; speaker.stop() }
        if cards.isEmpty {
            ContentUnavailableView("Chưa có cụm từ", systemImage: "text.book.closed",
                description: Text("Lưu cụm từ mẫu hoặc mở một từ trong thư viện và chọn Sửa nghĩa để thêm cụm từ."))
            Button("Xem cụm từ mẫu") { personal = false }.frame(maxWidth: .infinity)
        } else {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                ForEach(CollocationPractice.Mode.allCases, id: \.self) { mode in
                    let count = mode == .verb ? cards.filter { !$0.alternatives.isEmpty }.count : cards.count
                    if count > 0 { modeCard(mode, count: count) { start(cards, mode: mode) } }
                }
            }
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Tìm cụm từ hoặc nghĩa", text: $query).textFieldStyle(.plain)
                    .autocorrectionDisabled()
                if !query.isEmpty {
                    Button("Xóa tìm kiếm", systemImage: "xmark.circle.fill") { query = "" }
                        .labelStyle(.iconOnly).buttonStyle(.plain)
                }
            }.padding(.horizontal, 14).frame(minHeight: 44).background(surface, in: RoundedRectangle(cornerRadius: 14))
            Text("\(visible.count) cụm từ").font(.headline).foregroundStyle(.secondary)
            if visible.isEmpty { ContentUnavailableView.search(text: term) }
            LazyVStack(spacing: 12) {
                ForEach(visible) { card in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 4) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(card.phrase).font(.system(.title3, design: .rounded, weight: .bold))
                                Text(card.hint).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            listen(card)
                            if !personal {
                                let exists = saved.contains(card.id)
                                Button { save(card) } label: {
                                    Image(systemName: exists ? "bookmark.fill" : "bookmark")
                                        .frame(width: 44, height: 44).contentShape(Rectangle())
                                }.buttonStyle(.plain).foregroundStyle(accent)
                                    .accessibilityLabel(exists ? "Đã có trong thư viện" : "Lưu cụm từ")
                                    .disabled(exists || saving != nil)
                            }
                        }
                        if !card.example.isEmpty {
                            Divider()
                            example(card).font(.callout).lineSpacing(3)
                        }
                    }.padding(16).background(surface, in: RoundedRectangle(cornerRadius: 18))
                }
            }
        }
    }

    private func example(_ card: Collocation) -> Text {
        var text = AttributedString(card.example)
        if let range = text.range(of: card.phrase) {
            text[range].foregroundColor = accent
            text[range].inlinePresentationIntent = .stronglyEmphasized
        }
        return Text(text)
    }

    private func modeCard(_ mode: CollocationPractice.Mode, count: Int, run: @escaping () -> Void) -> some View {
        let verb = mode == .verb
        let base = verb ? Color(red: 0.02, green: 0.32, blue: 0.32) : Color(red: 0.24, green: 0.24, blue: 0.52)
        return Button(action: run) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: verb ? "checklist" : "pencil.line").font(.title2.bold())
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.footnote.bold())
                }.foregroundStyle(verb ? Color.mint : Color(red: 0.83, green: 0.82, blue: 1))
                Text(mode.rawValue).font(.headline).minimumScaleFactor(0.86)
                Text("\(min(count, 10)) câu").font(.subheadline).foregroundStyle(.white.opacity(0.86))
            }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(.white).background(base.gradient, in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain).accessibilityLabel(mode.rawValue)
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
            .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(accent)
            .frame(width: 36, height: 36).background(accent.opacity(0.1), in: Circle())
            .frame(width: 44, height: 44)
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
