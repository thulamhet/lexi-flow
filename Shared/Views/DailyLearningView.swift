import SwiftUI

struct PracticeTargets: View {
    @AppStorage("dailyQuizTarget") private var quiz = 10
    @AppStorage("dailyWritingTarget") private var writing = 5
    @AppStorage("dailyRetryTarget") private var retry = 3

    var body: some View {
        Stepper("Trắc nghiệm · \(quiz) câu", value: $quiz, in: 0...10)
        Stepper("Luyện viết · \(writing) từ", value: $writing, in: 0...20)
        Stepper("Luyện lại · \(retry) lỗi", value: $retry, in: 0...20)
        Text("Đặt 0 để bỏ nhiệm vụ. Mục tiêu tự giảm khi không đủ thẻ.")
            .font(.caption).foregroundStyle(.secondary)
    }
}

struct DailyLearningView: View {
    let model: LibraryViewModel
    let now: Date
    let target: Int
    let review: () -> Void
    @AppStorage("dailyQuizTarget") private var quiz = 10
    @AppStorage("dailyWritingTarget") private var writing = 5
    @AppStorage("dailyRetryTarget") private var retry = 3
    private struct Session: Identifiable {
        let id: DailyLearningPlan.Kind
        let cards: [VocabularySense]
        let direction: VocabularyQuiz.Direction
        let limit: Int
    }

    @State private var route: Session?

    var body: some View {
        let plan = DailyLearningPlan(items: model.items, activity: model.activity, history: model.learning,
                                     now: now, newTarget: target, quizTarget: quiz,
                                     writingTarget: writing, retryTarget: retry)
        VStack(alignment: .leading, spacing: 12) {
            if let error = model.learningFailure { Text(error).foregroundStyle(.red) }
            if !plan.missions.isEmpty {
                HStack {
                    Text("Kế hoạch hôm nay").font(.headline)
                    Spacer()
                    Text("\(plan.missions.filter(\.complete).count)/\(plan.missions.count) mục").foregroundStyle(.secondary)
                }
                ForEach(plan.missions) { mission in
                    Button { open(mission, plan) } label: {
                        HStack {
                            Image(systemName: mission.complete ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(mission.complete ? Color.teal : Color.secondary)
                            Text(mission.id.rawValue)
                            Spacer()
                            Text("\(mission.done)/\(mission.target)").monospacedDigit().foregroundStyle(.secondary)
                        }.padding(.vertical, 5).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(mission.complete)
                }
                if let next = plan.next {
                    Button { open(next, plan) } label: {
                        Text("Tiếp tục học · \(next.id.rawValue)").frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent).controlSize(.large)
                } else {
                    Label("Đã hoàn thành kế hoạch hôm nay", systemImage: "checkmark.seal.fill")
                        .foregroundStyle(.teal)
                }
            }
        }
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
        .sheet(item: $route) { session in
            if session.id == .quiz {
                QuizView(model: model, direction: session.direction, limit: session.limit)
            } else {
                WritingPracticeView(model: model, cards: session.cards, retry: session.id == .retry)
            }
        }
    }

    private func open(_ mission: DailyLearningPlan.Mission, _ plan: DailyLearningPlan) {
        if mission.id == .review || mission.id == .fresh {
            review()
            return
        }
        route = Session(id: mission.id, cards: mission.id == .retry ? plan.retry : plan.writing,
                        direction: plan.direction, limit: mission.target - mission.done)
    }
}
