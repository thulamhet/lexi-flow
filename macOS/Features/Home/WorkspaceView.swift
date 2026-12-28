import SwiftUI

enum WorkspacePage: String, CaseIterable {
    case overview = "Tổng quan"
    case library = "Từ vựng"
    case review = "Ôn tập"
    case topics = "Chủ đề IELTS"
    case practice = "Luyện tập"
    case statistics = "Thống kê"
    case settings = "Cài đặt"

    var symbol: String {
        switch self {
        case .statistics: "chart.bar"
        case .settings: "gearshape"
        case .overview: "square.grid.2x2"
        case .library: "books.vertical"
        case .review: "rectangle.stack"
        case .practice: "pencil.line"
        case .topics: "tag"
        }
    }
}

struct WorkspaceView: View {
    @State private var showingPhrases = false
    @State private var showingQuiz = false
    @State private var showingNotebook = false
    @Bindable var app: AppCoordinator
    @State private var notebook = false
    @AppStorage("dailyNewWordTarget") private var target = DailyGoal.standard
    @State private var now = Date()

    private var items: [VocabularySense] { app.library.items }

    var body: some View {
        let queue = GetDueReviews(items, at: now)
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Image(systemName: "book.pages.fill").font(.title2)
                        .frame(width: 36, height: 36).foregroundStyle(.white)
                        .background(.teal.gradient, in: RoundedRectangle(cornerRadius: 10))
                    Text("LexiFlow").font(.system(.title2, design: .rounded, weight: .bold))
                }.padding(.leading, 10).padding(.bottom, 24)
                ForEach(WorkspacePage.allCases, id: \.self) { page in
                    if page == .settings { Spacer(); Divider() }
                    Button { navigate(page) } label: {
                        HStack(spacing: 10) {
                            Image(systemName: page.symbol).frame(width: 20)
                            Text(page.rawValue).fontWeight(app.page == page ? .semibold : .regular)
                            Spacer()
                        }
                        .padding(10).contentShape(Rectangle())
                        .background(app.page == page ? Color.teal.opacity(0.17) : .clear, in: RoundedRectangle(cornerRadius: 8))
                    }.buttonStyle(.plain)
                        .accessibilityAddTraits(app.page == page ? .isSelected : [])
                }
            }.padding(.horizontal, 14).padding(.vertical, 24)
                .frame(width: 200).frame(maxHeight: .infinity).background(.regularMaterial)
            Divider()
            Group {
                if app.page == .library {
                    LibraryView(model: app.library, selected: $app.selectedSense, topic: $app.topicFilter)
                        .id(app.librarySession)
                } else if app.page == .settings {
                    WorkspaceSettings(model: app)
                } else if let failure = app.library.failure {
                    VStack {
                        Text(failure)
                        Button("Thử lại") { Task { await app.library.refresh() } }
                    }
                } else if app.library.loading && items.isEmpty {
                    ProgressView()
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
                            HStack {
                                Text(app.page.rawValue).font(.largeTitle.bold())
                                Spacer()
                                if app.page == .review {
                                    Button {
                                        showingNotebook = true
                                    } label: {
                                        Label("Ôn từ yếu · \(app.library.learning.mistakes.filter { !$0.resolved }.count)", systemImage: "book.closed")
                                    }
                                    .disabled(app.library.learning.mistakes.allSatisfy(\.resolved))
                                    .sheet(isPresented: $showingNotebook) { MistakeNotebook(model: app.library) }
                                }
                                if app.page == .review, let activity = app.library.activity {
                                    ReviewProgress(goal: DailyGoal(target: target, learned: activity.counts(on: now).newWords, items: items),
                                                   streak: activity.streak(asOf: now).current)
                                }
                            }
                            if app.page == .review || app.page == .practice {
                                PracticeLauncher(phrases: { showingPhrases = true }, quiz: { showingQuiz = true })
                                    .disabled(app.library.reviewing)
                                    .sheet(isPresented: $showingPhrases) { CollocationView(model: app.library) }
                                    .sheet(isPresented: $showingQuiz) { QuizView(model: app.library) }
                            }
                            switch app.page {
                            case .overview: overview(queue)
                            case .topics: topics
                            case .practice: StudyView(model: app.library)
                            case .review: DailyReviewView(model: app.library, queue: queue)
                            case .statistics:
                                if let activity = app.library.activity {
                                    WeeklyProgress(activity: activity, now: now)
                                    ActivityCalendar(activity: activity, now: now)
                                }
                                LibraryStatistics(items: items)
                            case .library, .settings: EmptyView()
                            }
                        }.padding(30).frame(maxWidth: 1000, alignment: .leading).frame(maxWidth: .infinity)
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }.onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            app.refresh()
            now = Date()
            if app.library.activity?.calendar.timeZone != Calendar.current.timeZone, !app.library.loading {
                Task { await app.library.refresh() }
            }
        }.onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            now = Date()
        }.onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            now = Date()
            Task { await app.library.refresh() }
        }.task(id: queue.next) {
            guard let next = queue.next else { return }
            do {
                try await Task.sleep(for: .seconds(max(0, next.timeIntervalSinceNow)))
                now = Date()
            } catch {}
        }.onChange(of: app.page) { now = Date()
        }.frame(minWidth: 900, minHeight: 530)
            .background(Color(nsColor: .windowBackgroundColor))
    }

    private func navigate(_ page: WorkspacePage, sense: UUID? = nil, filter: String? = nil) {
        app.selectedSense = sense
        app.topicFilter = filter
        app.page = page
    }

    @ViewBuilder private func overview(_ queue: GetDueReviews) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 10) {
                if let activity = app.library.activity {
                    let day = activity.counts(on: now)
                    let goal = DailyGoal(target: target, learned: day.newWords, items: items)
                    let streak = activity.streak(asOf: now).current
                    HStack(spacing: 12) {
                        Label("Chuỗi \(streak) ngày", systemImage: "flame.fill").foregroundStyle(.orange)
                        Text("Hôm nay · \(day.reviews) lượt ôn").foregroundStyle(.mint)
                    }.font(.headline)
                    Text(items.isEmpty ? "Lưu từ đầu tiên" : goal.target == 0 ? "Chưa có từ mới" : goal.remaining == 0 ? "Đã đạt mục tiêu từ mới!" :
                        "Còn \(goal.remaining) từ mới để đạt mục tiêu").font(.title.bold())
                    if day.reviews == 0 && streak > 0 {
                        Text("Chấm một thẻ hôm nay để giữ chuỗi.").font(.callout)
                    }
                } else if !app.library.loading {
                    Button("Tải lại tiến độ") { Task { await app.library.refresh() } }
                }
                if items.isEmpty {
                    if !app.trusted {
                        Text("Cấp quyền Trợ năng để đọc từ bạn chọn.")
                        Button("Cấp quyền Trợ năng") { app.request() }
                    } else if !app.enabled {
                        Button("Bật tra từ bằng nhấp đúp") { app.enabled = true }
                    } else {
                        Text("Nhấp đúp vào từ tiếng Anh trong trình duyệt, rồi bấm biểu tượng lưu bên cạnh nghĩa tiếng Việt.")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    if queue.due.isEmpty && queue.fresh.isEmpty, let next = queue.next {
                        Text("Lần ôn tiếp theo · " + next.formatted(date: .abbreviated, time: .shortened))
                        Button("Luyện gõ  →") { navigate(.practice) }
                    } else {
                        Button("Ôn ngay  ·  \(queue.due.count) đến hạn  ·  \(queue.fresh.count) thẻ mới") { navigate(.review) }
                    }
                }
            }.buttonStyle(.borderedProminent).tint(.teal).controlSize(.large)
            Spacer()
            if let activity = app.library.activity {
                Button { navigate(.settings) } label: {
                    GoalRing(goal: DailyGoal(target: target, learned: activity.counts(on: now).newWords, items: items))
                }.buttonStyle(.plain).help("Đổi mục tiêu hằng ngày").padding(.horizontal, 12)
            }
        }.padding(26).foregroundStyle(.white).environment(\.colorScheme, .dark)
            .background(StudyStyle.banner, in: RoundedRectangle(cornerRadius: 18))
        NotebookShortcut { notebook = true }
            .sheet(isPresented: $notebook) { MistakeNotebook(model: app.library) }
        if !items.isEmpty {
            DailyLearningView(model: app.library, now: now, target: target) { navigate(.review) }
        }
        HStack(spacing: 14) {
            metric("Từ đã lưu", "book.closed", .teal, Set(items.map(\.entry.id)).count)
            metric("Nghĩa", "text.quote", .indigo, items.count)
            metric("Yêu thích", "star.fill", .orange, Set(items.filter(\.entry.favorite).map(\.entry.id)).count)
        }
        HStack {
            Text("Gần đây").font(.system(.title2, design: .rounded, weight: .bold))
            Spacer()
            Button("Xem tất cả") { navigate(.library) }.buttonStyle(.link)
        }
        if items.isEmpty {
            Label("Từ và nghĩa đã lưu sẽ xuất hiện ở đây.", systemImage: "tray").foregroundStyle(.secondary)
        } else {
            VStack(spacing: 0) {
                ForEach(items.prefix(5)) { item in
                    Button { navigate(.library, sense: item.id) } label: {
                        HStack(spacing: 14) {
                            Text(verbatim: item.entry.lemma).font(.headline).frame(width: 160, alignment: .leading)
                            Text(verbatim: item.explanation.meaningVI).foregroundStyle(.secondary)
                            Spacer()
                            Text(item.explanation.cefrEstimate.isEmpty ? "" : "≈ " + item.explanation.cefrEstimate).font(.caption.bold()).foregroundStyle(.teal)
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }.lineLimit(1).padding(16).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    if item.id != items.prefix(5).last?.id { Divider().padding(.horizontal, 16) }
                }
            }.surface()
        }
    }

    private func metric(_ title: String, _ icon: String, _ color: Color, _ number: Int) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.title2).foregroundStyle(color)
                .frame(width: 40, height: 40).background(color.opacity(0.12), in: Circle())
            VStack(alignment: .leading) {
                Text(number, format: .number).font(.title.bold())
                Text(title).foregroundStyle(.secondary)
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).surface()
    }

    @ViewBuilder private var topics: some View {
        let counts = Dictionary(grouping: items.flatMap { Set($0.explanation.topics) }, by: { $0 })
        if counts.isEmpty {
            ContentUnavailableView("Chưa có chủ đề", systemImage: "tag",
                description: Text("Lưu phần giải thích AI có chủ đề IELTS để nhóm các nghĩa tại đây."))
        }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 14)], spacing: 14) {
            ForEach(counts.keys.sorted(), id: \.self) { name in
                Button { navigate(.library, filter: name) } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: "tag.fill").foregroundStyle(.teal)
                        Text(name).font(.headline).lineLimit(1)
                        Text("\(counts[name]?.count ?? 0) nghĩa").foregroundStyle(.secondary)
                    }.padding(18).frame(maxWidth: .infinity, alignment: .leading).surface()
                }.buttonStyle(.plain)
            }
        }
    }
}

extension View {
    func surface() -> some View {
        background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.quaternary))
    }
}
