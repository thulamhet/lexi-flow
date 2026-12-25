import SwiftUI

struct WordRowView: View {
    let item: VocabularySense

    var body: some View {
        let details = [item.explanation.partOfSpeech, item.explanation.phonetic]
            .filter { !$0.isEmpty }.joined(separator: "  ·  ")
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: item.entry.lemma).font(.system(.headline, design: .rounded))
                Spacer(minLength: 4)
                if item.entry.favorite {
                    Image(systemName: "star.fill").foregroundStyle(.orange).accessibilityLabel("Yêu thích")
                }
                if !item.explanation.cefrEstimate.isEmpty {
                    Text("≈ " + item.explanation.cefrEstimate).font(.caption.bold())
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.teal.opacity(0.14), in: Capsule())
                }
            }
            if !details.isEmpty {
                Text(verbatim: details).font(.subheadline).foregroundStyle(.secondary)
            }
            Text(verbatim: item.explanation.meaningVI).lineLimit(2)
        }.padding(.vertical, 6).accessibilityElement(children: .combine)
    }
}
