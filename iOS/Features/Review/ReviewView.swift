import SwiftUI

struct ReviewView: View {
    let model: LibraryViewModel
    @State private var showingPhrases = false
    @State private var showingQuiz = false
    @State private var showingNotebook = false
    @State private var pinned: VocabularySense?
    @State private var error: String?
    @State private var busy = false
    @State private var now = Date()
    @State private var speaker = Pronunciation()

    var body: some View {
        let queue = GetDueReviews(model.items, at: now)
        NavigationStack {
            Group {
                if let item = pinned {
                    ReviewCard(model: model, item: item, speaker: speaker, busy: busy, rate: rate)
                        .id(item.id)
                } else if model.loading {
                    ProgressView()
                } else if let next = queue.next {
                    ContentUnavailableView("Đã ôn hết thẻ", systemImage: "checkmark.seal.fill",
                        description: Text("Lần ôn tiếp theo \(next.formatted())"))
                } else {
                    ContentUnavailableView("Chưa có thẻ", systemImage: "rectangle.stack", description: Text("Thêm từ trong Thư viện để bắt đầu."))
                }
            }
            .navigationTitle("Ôn tập")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        speaker.stop()
                        showingNotebook = true
                    } label: {
                        Label("Ôn từ yếu · \(model.learning.mistakes.filter { !$0.resolved }.count)", systemImage: "book.closed")
                    }
                    .disabled(busy || model.loading || model.learning.mistakes.allSatisfy(\.resolved))
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                PracticeLauncher {
                    speaker.stop()
                    showingPhrases = true
                } quiz: {
                    speaker.stop()
                    showingQuiz = true
                }
                .disabled(busy || model.loading)
                .padding(.horizontal).padding(.vertical, 8)
                .background(.bar)
            }
            .sheet(isPresented: $showingPhrases) { CollocationView(model: model) }
            .sheet(isPresented: $showingQuiz) { QuizView(model: model) }
            .sheet(isPresented: $showingNotebook) { MistakeNotebook(model: model) }
            .safeAreaInset(edge: .top) {
                if let message = error ?? model.failure {
                    ErrorMessage(message: message).padding()
                }
            }
            .task(id: model.savedRevision) { selectCard() }
            .task(id: queue.next) {
                guard let next = queue.next else { return }
                do { try await Task.sleep(for: .seconds(max(0, next.timeIntervalSinceNow))) } catch { return }
                selectCard()
            }
            .onAppear { selectCard() }
            .onDisappear { speaker.stop() }
        }
    }

    private func selectCard() {
        now = Date()
        if let pinned, let current = model.items.first(where: { $0.id == pinned.id }),
           current.review == pinned.review && current.explanation.meaningVI == pinned.explanation.meaningVI { return }
        let queue = GetDueReviews(model.items, at: now)
        pinned = queue.due.first ?? queue.fresh.first
    }

    private func rate(_ rating: ReviewRating, linked: UUID?) {
        guard let pinned, !busy else { return }
        busy = true
        error = nil
        speaker.stop()
        Task {
            defer { busy = false }
            do { try await model.rate(pinned, rating, linkedAttempt: linked) }
            catch ReviewError.stale { error = "Thẻ đã thay đổi. Danh sách vừa được cập nhật." }
            catch { self.error = "Chưa lưu được lượt ôn. Vui lòng thử lại." }
            selectCard()
        }
    }
}

private struct ReviewCard: View {
    let model: LibraryViewModel
    let item: VocabularySense
    let speaker: Pronunciation
    let busy: Bool
    let rate: (ReviewRating, UUID?) -> Void
    @State private var linked: UUID?
    @State private var revealed = false
    @State private var answer = ""
    @AppStorage("mobileCloze") private var cloze = false
    @FocusState private var focused: Bool

    var body: some View {
        let exercise = cloze ? ClozeExercise(contexts: item.contexts) : nil
        ScrollView {
            VStack(spacing: 20) {
                Picker("Kiểu ôn", selection: $cloze) {
                    Text("Thẻ từ").tag(false)
                    Text("Điền từ").tag(true)
                }.pickerStyle(.segmented)
                VStack(spacing: 18) {
                    Text(item.review == nil ? "THẺ MỚI" : "ĐẾN HẠN").font(.caption.bold())
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(.teal.opacity(0.13), in: Capsule())
                    if let exercise {
                        Text(exercise.prompt).font(.title3)
                        if revealed {
                            Text(exercise.matches(answer) ? "Chính xác" : "Đáp án · \(exercise.answer)")
                                .foregroundStyle(AppColors.accent)
                        } else {
                            TextField("Nhập từ còn thiếu", text: $answer)
                                .textFieldStyle(.roundedBorder).autocorrectionDisabled().textInputAutocapitalization(.never)
                                .focused($focused).onSubmit { revealed = true }
                        }
                    } else if cloze {
                        Text("Chưa có câu phù hợp, ôn bằng thẻ từ.").font(.footnote)
                    }
                    if exercise == nil || revealed {
                        Text(item.entry.lemma).font(.system(.largeTitle, design: .rounded, weight: .bold))
                        Button("Phát âm", systemImage: "speaker.wave.2.fill") { speaker.play(item.entry.lemma) }
                        Text([item.explanation.partOfSpeech, item.explanation.phonetic].filter { !$0.isEmpty }.joined(separator: " · "))
                            .foregroundStyle(.secondary)
                    }
                    if revealed {
                        Divider()
                        Text(item.explanation.meaningVI).font(.title2.bold())
                        if !item.explanation.example.isEmpty { Text(item.explanation.example) }
                        if !item.explanation.exampleTranslation.isEmpty { Text(item.explanation.exampleTranslation).foregroundStyle(.secondary) }
                    }
                }
                .multilineTextAlignment(.center).padding(24).frame(maxWidth: .infinity, minHeight: 285)
                .background(.background, in: RoundedRectangle(cornerRadius: 24))
                if revealed {
                    Text("Bạn nhớ từ này đến mức nào?").font(.subheadline)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())]) {
                        ForEach(ReviewRating.allCases, id: \.rawValue) { rating in
                            Button { rate(rating, linked) } label: {
                                Text(rating.mobileLabel).frame(maxWidth: .infinity).padding(.vertical, 6)
                            }.buttonStyle(.bordered).tint(rating == .again ? .red : AppColors.accent)
                        }
                    }.disabled(busy)
                } else {
                    Button {
                        focused = false
                        revealed = true
                    } label: {
                        Text("Xem đáp án").frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent).controlSize(.large)
                }
            }.padding()
        }
        .background(Color(.systemGroupedBackground))
        .onChange(of: revealed) {
            guard revealed, cloze, !SaveVocabulary.key(answer).isEmpty,
                  let exercise = ClozeExercise(contexts: item.contexts) else { return }
            let event = LearningAttempt(senseID: item.id, kind: .cloze, correct: exercise.matches(answer),
                                        response: answer, expected: exercise.answer)
            linked = event.id
            model.record(event)
        }
        .onChange(of: cloze) { answer = ""; revealed = false; linked = nil }
    }
}

private extension ReviewRating {
    var mobileLabel: String {
        switch self {
        case .again: "Quên"
        case .hard: "Khó"
        case .good: "Nhớ"
        case .easy: "Dễ"
        }
    }
}
