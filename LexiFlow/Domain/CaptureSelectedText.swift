import Foundation

struct Target: Sendable, Equatable {
    let pid: Int32
    let bundle: String
    let point: CGPoint
}

struct CapturedText: Sendable {
    enum Method: String { case accessibility, clipboard }
    let text: String
    let source: String
    let method: Method
    let capturedAt = Date()
}

enum Selection: Sendable {
    case blocked, warmingUp, unsupported, found(String)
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
        if case .found(let raw) = result {
            return Self.validate(raw).map(Selection.found) ?? .blocked
        }
        return result
    }
}
