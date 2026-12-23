import SwiftUI

struct WordRowView: View {
    let item: VocabularySense

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.word) {
            HStack {
                Text(item.entry.lemma).font(AppTypography.word)
                Text(item.explanation.partOfSpeech).font(AppTypography.metadata).foregroundStyle(.secondary)
                if item.entry.favorite { Image(systemName: "star.fill").foregroundStyle(AppColors.warning) }
            }
            Text(item.explanation.meaningVI).foregroundStyle(.secondary).lineLimit(2)
        }.padding(.vertical, AppSpacing.rowInset)
    }
}
