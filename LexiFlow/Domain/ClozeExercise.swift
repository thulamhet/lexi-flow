import Foundation

struct ClozeExercise: Sendable {
    let sentence: String
    let prompt: String
    let answer: String

    init?(contexts: [SourceContext]) {
        for source in contexts {
            guard let sentence = source.sentence, sentence.count <= 500 else { continue }
            let target = Self.normalize(source.selectedText)
            guard target.contains(where: \.isLetter) else { continue }
            let literal = NSRegularExpression.escapedPattern(for: target)
                .replacingOccurrences(of: "'", with: "['’]")
                .replacingOccurrences(of: " ", with: #"\s+"#)
            let pattern = #"(?<![\p{L}\p{M}\p{N}_])"# + literal + #"(?![\p{L}\p{M}\p{N}_])"#
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { continue }
            let range = NSRange(sentence.startIndex..., in: sentence)
            guard let first = regex.firstMatch(in: sentence, range: range),
                  let match = Range(first.range, in: sentence) else { continue }
            let masked = regex.stringByReplacingMatches(in: sentence, range: range, withTemplate: "______")
            guard masked.contains(where: \.isLetter) else { continue }
            self.sentence = sentence
            prompt = masked
            answer = String(sentence[match])
            return
        }
        return nil
    }

    func matches(_ response: String) -> Bool {
        Self.normalize(response) == Self.normalize(answer)
    }

    private static func normalize(_ text: String) -> String {
        SaveVocabulary.key(text.replacingOccurrences(of: "’", with: "'"))
    }
}
