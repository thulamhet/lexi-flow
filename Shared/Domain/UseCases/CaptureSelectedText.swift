import Foundation

struct Target: Sendable, Equatable {
    let pid: Int32
    let bundle: String
    let point: CGPoint
    var isDrag = false
}

struct CapturedText: Sendable {
    enum Method: String { case accessibility, clipboard, manual }
    let text: String
    let source: String
    let method: Method
    var sentence: String? = nil
    let capturedAt = Date()
}

enum Selection: Sendable {
    case blocked, warmingUp, unsupported, found(String, String? = nil)
}

protocol TextCaptureService: Sendable {
    func read(_ target: Target) async -> Selection
}

struct CaptureSelectedText {
    let service: any TextCaptureService

    static func validate(_ raw: String) -> String? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count <= 150, text.range(of: "[A-Za-z]", options: .regularExpression) != nil,
              !text.contains("@"), !text.contains("://"), !text.lowercased().hasPrefix("www."),
              !text.contains(where: \.isNewline) else { return nil }
        return text
    }

    @MainActor func read(_ target: Target, isCurrent: () -> Bool = { true }) async -> Selection {
        guard !Task.isCancelled else { return .blocked }
        var result = await service.read(target)
        for delay in [60, 120, 240, 400, 600, 600, 600, 600, 600, 600, 600] {
            guard case .warmingUp = result else { break }
            do { try await Task.sleep(for: .milliseconds(delay)) } catch { return .blocked }
            guard !Task.isCancelled, isCurrent() else { return .blocked }
            result = await service.read(target)
        }
        guard !Task.isCancelled else { return .blocked }
        if case .found(let raw, let sentence) = result {
            return Self.validate(raw).map { .found($0, sentence) } ?? .blocked
        }
        return result
    }
}

enum SentenceContext {
    static func extract(_ word: String, from fragment: String, selection: NSRange? = nil) -> String? {
        let word = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty, fragment.utf16.count <= 8192 else { return nil }
        let range: Range<String.Index>
        if let selection {
            guard let exact = Range(selection, in: fragment),
                  fragment[exact].trimmingCharacters(in: .whitespacesAndNewlines) == word,
                  let match = fragment.range(of: word, range: exact) else { return nil }
            range = match
        } else {
            guard let first = fragment.range(of: word),
                  fragment[first.upperBound...].range(of: word) == nil else { return nil }
            range = first
        }
        var sentence: String?
        fragment.enumerateSubstrings(in: fragment.startIndex..., options: .bySentences) { part, bounds, _, stop in
            guard bounds.contains(range.lowerBound), bounds.upperBound >= range.upperBound, let part, part.count <= 500,
                  !part.contains("@"), !part.contains("://") else { return }
            let clean = part.trimmingCharacters(in: .whitespacesAndNewlines)
            sentence = clean == word ? nil : clean
            stop = true
        }
        return sentence
    }
}

enum SelectionWindow {
    static func sentence(for text: String, range: NSRange, count: Int?, read: (NSRange) -> String?) -> String? {
        guard range.location >= 0, range.location < Int.max - 1200,
              (1...150).contains(range.length), range.length == text.utf16.count else { return nil }
        let start = max(0, range.location - 500)
        let local = NSRange(location: range.location - start, length: range.length)
        let minimum = NSMaxRange(local)
        let limit = minimum + 500
        let length = count.flatMap { $0 >= NSMaxRange(range) ? min(limit, $0 - start) : nil } ?? limit
        var best = read(NSRange(location: start, length: length))
        if best == nil {
            var low = minimum
            var high = length - 1
            while low <= high {
                let mid = (low + high) / 2
                if let value = read(NSRange(location: start, length: mid)) {
                    best = value
                    low = mid + 1
                } else {
                    high = mid - 1
                }
            }
        }
        guard let best else { return nil }
        return SentenceContext.extract(text, from: best, selection: local)
    }
}
