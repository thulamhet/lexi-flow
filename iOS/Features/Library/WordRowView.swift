import SwiftUI

struct WordRowView: View {
    let item: VocabularySense

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(item.entry.lemma).font(.headline)
                Text(item.explanation.partOfSpeech).font(.caption).foregroundStyle(.secondary)
                if item.entry.favorite { Image(systemName: "star.fill").foregroundStyle(.orange) }
            }
            Text(item.explanation.meaningVI).foregroundStyle(.secondary).lineLimit(2)
        }.padding(.vertical, 4)
    }
}
