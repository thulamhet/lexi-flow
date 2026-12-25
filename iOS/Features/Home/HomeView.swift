import SwiftUI

struct HomeView: View {
    let model: LibraryViewModel
    let target: Int
    @Binding var tab: MobileTab
    @State private var notebook = false
    @State private var lookingUp = false
    @State private var adding = false
    @State private var path = [UUID]()

    var body: some View {
        NavigationStack(path: $path) {
            TimelineView(.everyMinute) { timeline in
                let now = timeline.date
                let queue = GetDueReviews(model.items, at: now)
                let goal = DailyGoal(target: target, learned: model.activity?.counts(on: now).newWords ?? 0, items: model.items)
                let ready = queue.due.count + queue.fresh.count
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Button { lookingUp = true } label: {
                            Label("Tra từ hoặc cụm từ tiếng Anh", systemImage: "magnifyingglass")
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading).padding()
                                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                        }.buttonStyle(.plain)
                        HStack {
                            Text(now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "vi_VN"))).capitalized)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Label("\(model.activity?.streak(asOf: now).current ?? 0) ngày", systemImage: "flame.fill")
                                .bold().padding(.horizontal, 10).padding(.vertical, 6)
                                .background(.orange.opacity(0.16), in: Capsule())
                        }.font(.subheadline)
                        VStack(alignment: .leading, spacing: 20) {
                            HStack(spacing: 20) {
                                ZStack {
                                    Circle().stroke(.white.opacity(0.2), lineWidth: 9)
                                    Circle().trim(from: 0, to: goal.fraction)
                                        .stroke(.mint, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                                        .rotationEffect(.degrees(-90))
                                    Text(goal.target == 0 ? "–" : "\(goal.learned)/\(goal.target)").font(.headline.monospacedDigit())
                                }.frame(width: 88, height: 88)
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("TỪ MỚI HÔM NAY").font(.caption.bold()).foregroundStyle(.mint)
                                    Text(goal.target == 0 ? "Chưa có từ mới" : goal.remaining == 0 ? "Đã đạt mục tiêu" : "Còn \(goal.remaining) từ").font(.system(.title2, design: .rounded, weight: .bold))
                                }
                            }
                            Divider().overlay(.white.opacity(0.25))
                            HStack {
                                Label("\(queue.due.count) đến hạn", systemImage: "clock")
                                Spacer()
                                Label("\(queue.fresh.count) thẻ mới", systemImage: "square.stack")
                            }.font(.subheadline.weight(.medium))
                            Button {
                                if model.items.isEmpty { adding = true }
                                else { tab = ready > 0 ? .review : .library }
                            } label: {
                                Text(model.items.isEmpty ? "Thêm từ đầu tiên" : ready > 0 ? "Bắt đầu ôn tập" : "Mở thư viện")
                                    .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                                    .foregroundStyle(Color(red: 0.03, green: 0.27, blue: 0.26))
                                    .background(.white, in: Capsule())
                            }
                        }.padding(22).foregroundStyle(.white)
                            .background(StudyStyle.banner, in: RoundedRectangle(cornerRadius: 26))
                        NotebookShortcut { notebook = true }
                            .sheet(isPresented: $notebook) { MistakeNotebook(model: model) }
                        if !model.items.isEmpty {
                            DailyLearningView(model: model, now: now, target: target) { tab = .review }
                        }
                        if let failure = model.failure { ErrorMessage(message: failure) }
                        if ready == 0, let next = queue.next {
                            Text("Lần ôn tiếp theo \(next.formatted())").foregroundStyle(.secondary)
                        }
                        if model.items.isEmpty {
                            Label("Bắt đầu với thư viện", systemImage: "books.vertical").font(.headline)
                            Text("Thêm từ ngay trên iPhone hoặc mở Cài đặt để đồng bộ từ Mac qua iCloud.").foregroundStyle(.secondary)
                        } else {
                            Text("Cập nhật gần đây").font(.title3.bold())
                            ForEach(model.items.prefix(5)) { item in
                                NavigationLink(value: item.id) {
                                    HStack {
                                        WordRowView(item: item)
                                        Spacer()
                                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                                    }.padding().background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                                }.buttonStyle(.plain)
                            }
                        }
                    }.padding(.horizontal, 20).padding(.vertical)
                }
                .refreshable { await model.refreshAfterImport() }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("LexiFlow")
            .navigationDestination(for: UUID.self) { WordDetailView(model: model, id: $0, path: $path) }
            .toolbar { Button("Thêm từ", systemImage: "plus") { adding = true } }
            .sheet(isPresented: $lookingUp) { LookupView(model: model) }
            .sheet(isPresented: $adding) { WordFormView(model: model, item: nil) }
        }
    }
}
