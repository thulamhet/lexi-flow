import SwiftUI

struct PracticeLauncher: View {
    let phrases: () -> Void
    let quiz: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { actions }
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 8) { actions }
        }
    }

    @ViewBuilder private var actions: some View {
        action("Cụm từ", "link", StudyStyle.ink, phrases)
        action("Trắc nghiệm", "list.bullet.rectangle", Color(red: 0.29, green: 0.26, blue: 0.65), quiz)
    }

    private func action(_ title: String, _ symbol: String, _ color: Color, _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label(title, systemImage: symbol)
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 48)
                .foregroundStyle(.white).background(color.gradient, in: RoundedRectangle(cornerRadius: 15))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title)
    }
}
