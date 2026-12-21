import AppKit

@MainActor struct ClipboardSnapshot {
    let revision: Int
    private let items: [NSPasteboardItem]

    init?(_ board: NSPasteboard) {
        revision = board.changeCount
        guard let originals = board.pasteboardItems else { return nil }
        var copies = [NSPasteboardItem]()
        var remaining = 4 * 1024 * 1024
        for item in originals {
            let copy = NSPasteboardItem()
            guard !item.types.isEmpty, item.types.allSatisfy({
                ([.string, .rtf, .html, .png, .tiff, .URL, .fileURL] as [NSPasteboard.PasteboardType]).contains($0)
            }) else { return nil }
            for type in item.types {
                guard let data = item.data(forType: type), data.count <= remaining,
                      copy.setData(data, forType: type) else { return nil }
                remaining -= data.count
            }
            copies.append(copy)
        }
        guard board.changeCount == revision else { return nil }
        items = copies
    }

    func restore(_ board: NSPasteboard, after copy: Int) -> Bool {
        guard copy == revision + 1, board.changeCount == copy else { return false }
        board.clearContents()
        return items.isEmpty || board.writeObjects(items)
    }
}
