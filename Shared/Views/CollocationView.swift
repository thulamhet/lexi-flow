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
    @State private var pool = [Collocation]()
    private var accent: Color { scheme == .dark ? .mint : Color(red: 0.02, green: 0.39, blue: 0.37) }
    private var surface: Color { scheme == .dark ? Color(white: 0.14) : .white }
    private var canvas: Color { scheme == .dark ? Color(white: 0.08) : Color(red: 0.95, green: 0.97, blue: 0.97) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if round != nil {
                    Button {
                        speaker.stop()
                        round = nil
                    } label: {
                        Image(systemName: "chevron.backward").frame(width: 44, height: 44).contentShape(Rectangle())
                    }.accessibilityLabel("Danh sách")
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
            footer.padding(.horizontal, 18).padding(.bottom, 12)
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
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Tìm cụm từ hoặc nghĩa", text: $query, prompt: Text("Tìm cụm từ hoặc nghĩa").foregroundColor(.primary.opacity(0.65))).textFieldStyle(.plain)
                    .autocorrectionDisabled()
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44).contentShape(Rectangle())
                    }.accessibilityLabel("Xóa tìm kiếm").buttonStyle(.plain)
                }
            }.padding(.horizontal, 14).frame(minHeight: 44).background(surface, in: RoundedRectangle(cornerRadius: 14))
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                ForEach(CollocationPractice.Mode.allCases, id: \.self) { mode in
                    let count = mode == .verb ? visible.filter { !$0.alternatives.isEmpty }.count : visible.count
                    if count > 0 { modeCard(mode, count: count) { pool = visible; start(visible, mode: mode) } }
                }
            }
            Text("\(visible.count) cụm từ").font(.headline).foregroundStyle(.primary.opacity(0.75))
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
                                    Group {
                                        if saving == card.id { ProgressView().controlSize(.small) }
                                        else { Image(systemName: exists ? "bookmark.fill" : "bookmark") }
                                    }.frame(width: 44, height: 44).contentShape(Rectangle())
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
            Text("Câu \(quiz.index + 1)/\(quiz.questions.count)").font(.headline.monospacedDigit())
            Spacer()
            Text(quiz.mode.rawValue).font(.subheadline).foregroundStyle(.primary.opacity(0.72))
        }
        HStack(spacing: 4) {
            ForEach(quiz.questions.indices, id: \.self) { index in
                Capsule().fill(index <= quiz.index ? accent : Color.secondary.opacity(0.2)).frame(height: 6)
            }
        }.accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 12) {
            Text(q.item.hint).font(.headline).foregroundStyle(accent)
            if !q.prompt.isEmpty {
                Text(q.prompt).font(.system(.title2, design: .rounded, weight: .semibold))
                    .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
            }
            if quiz.mode == .phrase {
                Text(q.item.pattern).font(.body.monospaced()).foregroundStyle(.secondary)
            }
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
            .background(surface, in: RoundedRectangle(cornerRadius: 20))
        if quiz.mode == .verb {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                ForEach(q.choices.indices, id: \.self) { index in
                    let choice = q.choices[index]
                    let solved = quiz.correct != nil && choice == q.answer
                    let wrong = quiz.correct == false && choice == response
                    let tone = wrong ? errorTone : accent
                    Button {
                        guard round?.current?.item.id == q.item.id, round?.correct == nil else { return }
                        response = choice
                        round?.check(choice)
                    } label: {
                        HStack(spacing: 8) {
                            Group {
                                if solved || wrong {
                                    Image(systemName: solved ? "checkmark" : "xmark")
                                } else {
                                    Text(["A", "B", "C", "D"][index])
                                }
                            }.font(.footnote.bold()).frame(width: 28, height: 28)
                                .foregroundStyle(tone).background(tone.opacity(0.12), in: Circle())
                            Text(choice).font(.headline)
                            Spacer(minLength: 0)
                        }.padding(12).frame(minHeight: 60)
                            .background(surface, in: RoundedRectangle(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(solved || wrong ? tone : .clear, lineWidth: 2))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).allowsHitTesting(quiz.correct == nil)
                        .accessibilityLabel(choice)
                        .accessibilityValue(solved ? "Đáp án đúng" : wrong ? "Đã chọn sai" : "")
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("Câu trả lời").font(.subheadline.bold())
                TextField("Nhập cả cụm từ", text: $response)
                    .textFieldStyle(.plain).padding(14)
                    .background(surface, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(focused ? accent : .secondary.opacity(0.35)))
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never).submitLabel(.done)
                    #endif
                    .focused($focused).disabled(quiz.correct != nil)
                    .onSubmit(check).onAppear { focused = true }
            }
        }
        if let correct = quiz.correct {
            let tone = correct ? accent : errorTone
            VStack(alignment: .leading, spacing: 6) {
                if !correct {
                    Text(quiz.mode == .verb ? "Bạn chọn “\(response)”" : "Bạn nhập “\(response)”")
                        .font(.subheadline).foregroundStyle(.primary)
                }
                Label(correct ? "Chính xác!" : "Cụm từ cần nhớ", systemImage: correct ? "checkmark.circle.fill" : "arrow.counterclockwise.circle.fill")
                    .font(.subheadline.bold()).foregroundStyle(tone)
                HStack {
                    Text(q.item.phrase).font(.title3.bold())
                    Spacer()
                    listen(q.item)
                }
                if !q.item.example.isEmpty { example(q.item).lineSpacing(3) }
            }.padding(16).background(tone.opacity(0.09), in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private var errorTone: Color {
        scheme == .dark ? Color.orange : Color(red: 0.61, green: 0.25, blue: 0.04)
    }

    @ViewBuilder private var footer: some View {
        if let quiz = round, quiz.current != nil {
            if quiz.correct != nil {
                action(quiz.index + 1 == quiz.questions.count ? "Xem kết quả" : "Câu tiếp theo") {
                    speaker.stop()
                    response = ""
                    round?.advance()
                }
            } else if quiz.mode == .phrase {
                action("Kiểm tra", run: check).disabled(Collocation.key(response).isEmpty)
            }
        }
    }

    @ViewBuilder private func results(_ quiz: CollocationPractice) -> some View {
        let total = quiz.questions.count
        let score = total - quiz.missed.count
        VStack(spacing: 14) {
            ZStack {
                Circle().stroke(accent.opacity(0.14), lineWidth: 10)
                Circle().trim(from: 0, to: Double(score) / Double(total))
                    .stroke(accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(score)/\(total)").font(.system(.title, design: .rounded, weight: .bold)).minimumScaleFactor(0.6)
            }.frame(width: 110, height: 110).padding(8)
            Text(score == total ? "Đúng tất cả!" : "Hoàn thành lượt luyện").font(.title3.bold())
            Text("\(score) câu đúng · \(quiz.missed.count) câu sai").foregroundStyle(.secondary)
        }.padding(20).frame(maxWidth: .infinity).background(surface, in: RoundedRectangle(cornerRadius: 20))
        if !quiz.missed.isEmpty {
            action("Luyện lại câu sai") { start(quiz.missed, mode: quiz.mode) }
        }
        Button("Làm lượt mới") {
            start(pool, mode: quiz.mode)
        }.buttonStyle(.bordered).controlSize(.large).frame(maxWidth: .infinity)
        ForEach(quiz.missed) { item in
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(item.phrase).font(.headline)
                    Spacer()
                    listen(item)
                }
                Text(item.hint).foregroundStyle(.secondary)
                if !item.example.isEmpty { example(item) }
            }.padding(16).background(surface, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private func action(_ title: String, run: @escaping () -> Void) -> some View {
        Button(action: run) { Text(title).font(.headline).frame(maxWidth: .infinity, minHeight: 26) }
            .buttonStyle(.borderedProminent).controlSize(.large)
            .tint(Color(red: 0.02, green: 0.38, blue: 0.36)).foregroundStyle(.white)
    }

    private func listen(_ card: Collocation) -> some View {
        Button { speaker.play(card.phrase) } label: {
            Image(systemName: "speaker.wave.2.fill").foregroundStyle(accent)
                .frame(width: 36, height: 36).background(accent.opacity(0.1), in: Circle())
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("Nghe " + card.phrase)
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
