import SwiftUI

struct GoalRing: View {
    let goal: DailyGoal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.15), lineWidth: 8)
            Circle().trim(from: 0, to: goal.fraction)
                .stroke(.mint, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: goal.fraction)
            VStack(spacing: 3) {
                Text(goal.target == 0 ? "–" : "\(goal.learned)/\(goal.target)")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
                Text("từ mới").font(.callout).foregroundStyle(.mint)
            }.padding(10)
        }.frame(width: 108, height: 108)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Mục tiêu hôm nay")
            .accessibilityValue("\(goal.learned) trên \(goal.target) từ mới")
    }
}

struct ReviewProgress: View {
    let goal: DailyGoal
    let streak: Int

    var body: some View {
        HStack(spacing: 14) {
            Label("\(streak) ngày", systemImage: "flame.fill")
                .foregroundStyle(.orange).accessibilityLabel("Chuỗi \(streak) ngày")
            ProgressView(value: goal.fraction).tint(.teal).frame(width: 90)
                .accessibilityHidden(true)
            Text(goal.target == 0 ? "Chưa có từ mới" : "\(goal.learned)/\(goal.target) từ mới").monospacedDigit()
            if goal.remaining == 0 {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.teal)
                    .accessibilityLabel("Đã đạt mục tiêu")
            }
        }.font(.headline)
    }
}
