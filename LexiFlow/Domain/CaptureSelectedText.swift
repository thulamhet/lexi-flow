import Foundation

struct Target: Sendable, Equatable {
    let pid: Int32
    let bundle: String
    let point: CGPoint
    var isDrag = false
}

struct CapturedText: Sendable {
    enum Method: String { case accessibility, clipboard }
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

    func read(_ target: Target) async -> Selection {
        guard !Task.isCancelled else { return .blocked }
        let result = await service.read(target)
        guard !Task.isCancelled else { return .blocked }
        if case .found(let raw, let sentence) = result {
            return Self.validate(raw).map { .found($0, sentence) } ?? .blocked
        }
        return result
    }
}

enum SentenceContext {
    static func extract(_ word: String, from fragment: String, selection: NSRange? = nil) -> String? {
        guard !word.isEmpty, fragment.utf16.count <= 8192 else { return nil }
        let range: Range<String.Index>
        if let selection {
            guard let exact = Range(selection, in: fragment), fragment[exact] == word else { return nil }
            range = exact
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
