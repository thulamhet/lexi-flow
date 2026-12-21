import SwiftUI

struct LookupView: View {
    let selection: CapturedText
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("LexiFlow", systemImage: "book.closed").foregroundStyle(.secondary)
                Spacer()
                Button(action: close) { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).accessibilityLabel("Close")
            }
            Text(verbatim: selection.text).font(.title2.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            #if DEBUG
            Text("\(selection.source) · \(selection.method.rawValue)").font(.caption).foregroundStyle(.secondary)
            #endif
        }
        .padding(16).frame(width: 340, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}
