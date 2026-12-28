import SwiftUI

private enum LookupInk {
    static let paper = adaptive(0xFFFEFA, 0x171C1B)
    static let inset = adaptive(0xF1F4EF, 0x242D2A)
    static let text = adaptive(0x18221E, 0xF5F7F2)
    static let detail = adaptive(0x485950, 0xBACBC2)
    static let accent = adaptive(0x155C42, 0x94E7BE)
    static let action = adaptive(0x14543E, 0xA0E7C4)
    static let onAction = adaptive(0xFFFFFF, 0x112A20)

    private static func adaptive(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(rgb >> 16) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
}

private struct LookupButtonStyle: ButtonStyle {
    var prominent = false
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.horizontal, prominent ? 14 : 8)
            .frame(minWidth: 30, minHeight: prominent ? 38 : 30)
            .foregroundStyle(prominent ? LookupInk.onAction : LookupInk.accent)
            .background(prominent ? LookupInk.action : LookupInk.inset, in: RoundedRectangle(cornerRadius: 9))
            .overlay {
                RoundedRectangle(cornerRadius: 9)
                    .stroke(LookupInk.accent.opacity(hovering && enabled ? 0.75 : 0.14))
            }
            .contentShape(Rectangle())
            .opacity(enabled ? (configuration.isPressed ? 0.76 : 1) : 0.65)
            .onHover { hovering = $0 }
    }
}

struct LookupView: View {
    let library: LibraryViewModel
    let selection: CapturedText
    let state: LookupViewModel.State
    let pronounce: () -> Void
    let close: () -> Void
    let openSense: (UUID) -> Void
    @State private var saved: [SavedMeaning] = []
    @State private var savingAll = false
    @State private var batchFailed = false

    private struct Request: Equatable {
        let lemmas: [String]
        let revision: Int
    }

    private var request: Request {
        var lemmas = [selection.text]
        switch state {
        case .dictionary(let result):
            lemmas += result.entries.map(\.lemma)
            if let explanation = result.explanation { lemmas.append(explanation.lemma) }
        case .ready(let value): lemmas.append(value.lemma)
        case .credits: lemmas = []
        default: break
        }
        return Request(lemmas: lemmas, revision: library.savedRevision)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 10) {
                Text(verbatim: selection.text).font(.system(.title, design: .rounded, weight: .bold)).lineLimit(2)
                Button(action: pronounce) { Image(systemName: "speaker.wave.2.fill") }
                    .buttonStyle(LookupButtonStyle()).accessibilityLabel("Nghe phát âm").help("Nghe phát âm")
                Spacer()
                if !saved.isEmpty {
                    Label("Đã lưu · \(saved.count)", systemImage: "bookmark.fill")
                        .font(.callout.bold()).foregroundStyle(LookupInk.accent).fixedSize()
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(LookupInk.inset, in: Capsule())
                }
                Button(action: close) { Image(systemName: "xmark").foregroundStyle(LookupInk.detail) }
                    .buttonStyle(LookupButtonStyle()).accessibilityLabel("Đóng")
            }
            Divider()
            switch state {
            case .credits(let text):
                Text(verbatim: text).font(.callout).fixedSize(horizontal: false, vertical: true)
            case .dictionary(let result):
                dictionaryBody(result)
            case .loading:
                savedRows
                source
                progress("Đang tra trên máy…")
            case .meaning(let meaning):
                savedRows
                meaningText(meaning)
                source
                progress("Đang tải ví dụ và cách dùng…")
            case .empty:
                savedRows
                source
                Text("Chưa có kết quả. Chọn lại từ để thử lại.")
            case .failed(let message):
                savedRows
                source
                Text(verbatim: message).foregroundStyle(LookupInk.detail)
            case .ready(let entry):
                meaningText(entry.meaningVI)
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        savedRows
                        source
                        ExplanationDetails(entry: entry)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 6)
                }.frame(height: 275)
                Divider()
                SaveButton(library: library, selection: selection, entry: entry)
            }
        }
        .task(id: request) {
            let query = request
            let results = try? await library.saved(lemmas: query.lemmas)
            guard !Task.isCancelled, query == request else { return }
            saved = results ?? []
        }
        .foregroundStyle(LookupInk.text)
        .tint(LookupInk.accent)
        .padding(18).frame(width: 410, alignment: .leading)
        .background(LookupInk.paper, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(LookupInk.detail.opacity(0.28)))
    }

    @ViewBuilder private var savedRows: some View {
        if !saved.isEmpty {
            VStack(spacing: 6) {
                ForEach(saved) { item in
                    Button { openSense(item.id) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.lemma + " · " + item.meaning).font(.headline).lineLimit(2)
                                if let state = item.review {
                                    Text("\(state.count) lượt ôn · " + (state.due <= Date() ? "Đến hạn" :
                                        "Ôn tiếp " + state.due.formatted(date: .abbreviated, time: .shortened)))
                                        .font(.caption).foregroundStyle(LookupInk.detail)
                                } else {
                                    Text("Chưa ôn").font(.caption).foregroundStyle(LookupInk.detail)
                                }
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right").foregroundStyle(LookupInk.accent)
                        }.padding(9).background(LookupInk.inset, in: RoundedRectangle(cornerRadius: 8))
                    }.buttonStyle(.plain).help("Mở nghĩa này trong thư viện")
                }
            }
        }
    }

    private func dictionaryBody(_ result: DictionaryResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Thích Học", systemImage: "book.closed").foregroundStyle(LookupInk.detail)
                Spacer()
                if let value = result.explanation?.meaningVI ?? result.preview,
                   result.entries.count > 1 || result.entries.first?.meanings.count != 1 {
                    Text("AI · " + value).foregroundStyle(LookupInk.accent).lineLimit(2).help(value)
                }
            }.font(.callout.bold())
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(result.entries.indices, id: \.self) { index in
                        let entry = result.entries[index]
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                if entry.lemma.lowercased() != selection.text.lowercased() {
                                    Text(verbatim: entry.lemma).font(.headline)
                                }
                                if !entry.part.isEmpty {
                                    Text(verbatim: entry.part).font(.callout.bold())
                                        .foregroundStyle(LookupInk.accent)
                                        .padding(.horizontal, 8).padding(.vertical, 3)
                                        .background(LookupInk.inset, in: Capsule())
                                }
                                Text(verbatim: entry.ipa).font(.body).foregroundStyle(LookupInk.detail)
                            }
                            ForEach(entry.meanings.indices, id: \.self) { i in
                                if i > 0 { Divider().padding(.leading, 25) }
                                HStack(alignment: .firstTextBaseline, spacing: 7) {
                                    Text(String(i + 1)).monospacedDigit().font(.callout.bold())
                                        .foregroundStyle(LookupInk.detail).frame(minWidth: 18)
                                    DictionaryRow(library: library, selection: selection, entry: entry, meaning: entry.meanings[i])
                                }
                            }
                        }
                        if index + 1 < result.entries.count { Divider() }
                    }
                    if !saved.isEmpty {
                        DisclosureGroup("Trong thư viện (\(saved.count))") {
                            savedRows.padding(.top, 6)
                        }.font(.callout.bold())
                    }
                    source
                    if let value = result.explanation {
                        Divider()
                        Label("Giải thích AI", systemImage: "sparkles").font(.headline)
                        ExplanationDetails(entry: value)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 8)
            }.frame(height: result.offline ? 190 : 290).disabled(savingAll)
            Button {
                guard !savingAll else { return }
                savingAll = true
                batchFailed = false
                Task {
                    do {
                        try await library.saveAllMeanings(result.entries, selection: selection)
                        close()
                    } catch {
                        batchFailed = true
                        savingAll = false
                    }
                }
            } label: {
                Label(savingAll ? "Đang lưu…" : batchFailed ? "Lưu thất bại · Thử lại" : "Lưu tất cả nghĩa",
                      systemImage: batchFailed ? "arrow.clockwise" : "bookmark.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(LookupButtonStyle(prominent: true))
            .disabled(savingAll || !result.entries.contains { !$0.meanings.isEmpty })
            .help("Lưu tất cả nghĩa từ điển kèm câu gốc rồi đóng bảng tra")
            if !result.offline {
                Divider()
                Group {
                    if let value = result.explanation {
                        SaveButton(library: library, selection: selection, entry: value, isSupplement: true)
                    } else if let message = result.failure {
                        Text(message).font(.caption).foregroundStyle(LookupInk.detail).lineLimit(2)
                    } else {
                        progress("Đang tải ví dụ và cách dùng…")
                    }
                }.frame(height: 32).disabled(savingAll)
            }
        }
    }

    private var source: some View {
        Group {
            if let sentence = selection.sentence, !sentence.isEmpty {
                Text(verbatim: sentence).font(.body).lineSpacing(3).lineLimit(4)
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(LookupInk.inset, in: RoundedRectangle(cornerRadius: 9))
                    .help(sentence)
            } else {
                Text("Nghĩa phổ biến · Không có câu gốc").font(.callout)
            }
        }.foregroundStyle(LookupInk.detail)
    }

    private func progress(_ label: String) -> some View {
        HStack { ProgressView().controlSize(.small); Text(label).foregroundStyle(LookupInk.detail) }
    }

    private func meaningText(_ meaning: String) -> some View {
        Text(verbatim: meaning).font(.title3.bold()).foregroundStyle(LookupInk.text).lineLimit(3)
    }
}

private struct DictionaryRow: View {
    let library: LibraryViewModel
    let selection: CapturedText
    let entry: DictionaryEntry
    let meaning: String
    @State private var saving = false
    @State private var saved = false
    @State private var failed = false

    var body: some View {
        HStack {
            Text(verbatim: meaning).font(.title3.weight(.medium)).foregroundStyle(LookupInk.text)
                .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button {
                saving = true
                Task {
                    defer { saving = false }
                    do {
                        try await library.saveDictionary(entry, meaning: meaning, selection: selection)
                        saved = true
                        failed = false
                    } catch { failed = true }
                }
            } label: {
                Image(systemName: saved ? "checkmark" : failed ? "exclamationmark.arrow.triangle.2.circlepath" : "bookmark")
            }
            .buttonStyle(LookupButtonStyle())
            .disabled(saving || saved)
            .help(saved ? "Đã lưu" : failed ? "Lưu thất bại, thử lại" : "Lưu nghĩa này ngay")
            .accessibilityLabel(saved ? "Đã lưu" : "Lưu nghĩa " + meaning)
        }
    }
}

private struct SaveButton: View {
    let library: LibraryViewModel
    let selection: CapturedText
    let entry: Explanation
    var isSupplement = false
    enum Status { case idle, saving, saved, failed }
    @State private var status = Status.idle

    var body: some View {
        HStack {
            Text(status == .failed ? "Lưu thất bại" : "Thư viện trên máy").font(.callout).foregroundStyle(LookupInk.detail)
            Spacer()
            Button {
                status = .saving
                Task {
                    do {
                        try await library.save(entry, selection: selection)
                        status = .saved
                    } catch { status = .failed }
                }
            } label: {
                switch status {
                case .idle: Label(isSupplement ? "Lưu giải thích AI" : "Lưu từ", systemImage: "bookmark")
                case .saving: Text("Đang lưu…")
                case .saved: Label("Đã lưu", systemImage: "checkmark")
                case .failed: Text("Thử lại")
                }
            }
            .buttonStyle(LookupButtonStyle(prominent: !isSupplement))
            .disabled(status == .saving || status == .saved)
            .help("Lưu nghĩa, ví dụ, câu gốc và ứng dụng nguồn trên máy")
        }
    }
}

struct ExplanationDetails: View {
    let entry: Explanation

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(verbatim: [entry.lemma, entry.partOfSpeech, entry.phonetic]
                    .filter { !$0.isEmpty }.joined(separator: " · "))
                Spacer()
                if !entry.cefrEstimate.isEmpty {
                    Text("≈ \(entry.cefrEstimate)").font(.caption.bold()).padding(.horizontal, 7)
                        .padding(.vertical, 3).background(.teal.opacity(0.12), in: Capsule()).help("CEFR ước lượng")
                } else {
                    Label("Thích Học", systemImage: "book.closed")
                }
            }.foregroundStyle(.secondary)
            if !entry.definitionEN.isEmpty { Text(verbatim: entry.definitionEN) }
            if !entry.example.isEmpty {
                Divider()
                Text("Ví dụ").font(.headline)
                Text(verbatim: entry.example).italic()
                if !entry.exampleTranslation.isEmpty { Text(verbatim: entry.exampleTranslation).foregroundStyle(.secondary) }
            }
            if !entry.collocations.isEmpty { line("Cụm từ", entry.collocations) }
            if !entry.synonyms.isEmpty { line("Đồng nghĩa", entry.synonyms) }
            if !entry.topics.isEmpty { line("Chủ đề", entry.topics) }
        }
    }

    private func line(_ title: String, _ values: [String]) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.callout).foregroundStyle(.secondary).frame(width: 76, alignment: .leading)
            Text(verbatim: values.joined(separator: " · "))
        }
    }
}
