import Foundation

@MainActor final class ShareImporter {
    private var importing = false

    func drain(into model: LibraryViewModel, from folder: URL? = SharedLookup.inbox) async {
        guard !importing, let folder, FileManager.default.fileExists(atPath: folder.path) else { return }
        importing = true
        defer { importing = false }
        var failed = false
        do {
            let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            for url in files where ["json", "explanation"].contains(url.pathExtension) {
                do {
                    let data = try Data(contentsOf: url)
                    let decoder = JSONDecoder()
                    if url.pathExtension == "explanation" {
                        let item = try decoder.decode(SharedExplanation.self, from: data)
                        let selection = CapturedText(text: item.text, source: "LexiFlow Translate", method: .manual)
                        try await model.save(item.value, selection: selection)
                        try FileManager.default.removeItem(at: url)
                        continue
                    }
                    var pending = try (try? decoder.decode([SharedLookup].self, from: data))
                        ?? [decoder.decode(SharedLookup.self, from: data)]
                    while let item = pending.last {
                        let selection = CapturedText(text: item.text, source: "LexiFlow Share", method: .manual)
                        try await model.saveDictionary(item.entry, meaning: item.meaning, selection: selection)
                        pending.removeLast()
                        if !pending.isEmpty {
                            try JSONEncoder().encode(pending).write(to: url, options: .atomic)
                        }
                    }
                    try FileManager.default.removeItem(at: url)
                } catch {
                    failed = true
                }
            }
        } catch {
            failed = true
        }
        if failed { model.failure = "Chưa nhập được một số từ đã chia sẻ. LexiFlow sẽ thử lại khi mở app." }
    }
}
