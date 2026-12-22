import SwiftUI

struct LookupView: View {
    let selection: CapturedText
    let state: LookupViewModel.State
    let pronounce: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: selection.text).font(.title2.bold()).lineLimit(2)
                Spacer()
                Button(action: pronounce) { Image(systemName: "speaker.wave.2.fill") }
                    .buttonStyle(.plain).accessibilityLabel("Nghe phát âm").help("Nghe phát âm")
                Button(action: close) { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Đóng")
            }
            if let sentence = selection.sentence {
                Text(verbatim: sentence).font(.callout).foregroundStyle(.secondary).lineLimit(4)
            } else {
                Text("Không lấy được câu gốc · Tra nghĩa phổ biến").font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            switch state {
            case .loading:
                HStack { ProgressView().controlSize(.small); Text("Đang tra trên máy…") }
            case .meaning(let meaning):
                meaningText(meaning)
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("Đang tải ví dụ và cách dùng…").font(.caption).foregroundStyle(.secondary)
                }
            case .empty: Text("Chưa có kết quả. Chọn lại từ để thử lại.")
            case .failed(let message): Text(verbatim: message).foregroundStyle(.secondary)
            case .ready(let entry):
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        meaningText(entry.meaningVI)
                        Text(verbatim: "\(entry.lemma) · \(entry.partOfSpeech) · \(entry.phonetic) · ≈ \(entry.cefrEstimate)")
                            .font(.callout).foregroundStyle(.secondary)
                        Text(verbatim: entry.definitionEN)
                        line("Cụm từ", entry.collocations)
                        line("Đồng nghĩa", entry.synonyms)
                        Divider()
                        Text("VÍ DỤ IELTS").font(.caption.bold()).foregroundStyle(.secondary)
                        Text(verbatim: entry.example).italic()
                        Text(verbatim: entry.exampleTranslation).foregroundStyle(.secondary)
                        line("Chủ đề", entry.topics)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 8)
                }.frame(height: 290)
            }
        }
        .padding(18).frame(width: 390, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func meaningText(_ meaning: String) -> some View {
        Text(verbatim: meaning).font(.title3.bold()).foregroundStyle(.teal)
    }

    private func line(_ label: String, _ values: [String]) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(verbatim: values.joined(separator: "  ·  "))
        }
    }
}
