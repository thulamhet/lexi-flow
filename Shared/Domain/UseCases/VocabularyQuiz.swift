import Foundation

struct VocabularyQuiz {
    enum Direction: String, CaseIterable {
        case english = "Anh → Việt"
        case vietnamese = "Việt → Anh"
    }

    struct Question: Identifiable {
        let id: UUID
        let prompt: String
        let answer: String
        let choices: [String]
    }

    let questions: [Question]
    private(set) var index = 0
    private(set) var selected: String?
    private(set) var mistakes = [Question]()
    var current: Question? { questions.indices.contains(index) ? questions[index] : nil }
    var score: Int { index + (selected == nil ? 0 : 1) - mistakes.count }

    static func capacity(_ items: [VocabularySense], direction: Direction) -> Int {
        var known = [String: Set<String>]()
        var answers = Set<String>()
        for item in items {
            let english = SaveVocabulary.key(item.entry.lemma)
            let vietnamese = SaveVocabulary.key(item.explanation.meaningVI)
            guard !english.isEmpty, !vietnamese.isEmpty else { continue }
            let prompt = direction == .english ? english : vietnamese
            let answer = direction == .english ? vietnamese : english
            answers.insert(answer)
            known[prompt, default: []].insert(answer)
        }
        return known.values.filter { answers.count - $0.count >= 3 }.count
    }

    init(items: [VocabularySense], direction: Direction, now: Date = .now, limit: Int = 10) {
        struct Pair {
            let id: UUID
            let prompt: String
            let answer: String
            let priority: Double
        }
        let pairs = items.compactMap { item -> Pair? in
            let en = item.entry.lemma.trimmingCharacters(in: .whitespacesAndNewlines)
            let vi = item.explanation.meaningVI.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !SaveVocabulary.key(en).isEmpty, !SaveVocabulary.key(vi).isEmpty else { return nil }
            let review = item.review
            let priority = (review?.phase == .relearning ? 30.0 : 0)
                + ((review?.due ?? .distantFuture) <= now ? 15.0 : 0)
                + (review?.difficulty ?? 0)
            return Pair(id: item.id, prompt: direction == .english ? en : vi,
                        answer: direction == .english ? vi : en, priority: priority)
        }
        let known = Dictionary(grouping: pairs) { SaveVocabulary.key($0.prompt) }
        let answers = Dictionary(pairs.map { (SaveVocabulary.key($0.answer), $0.answer) },
                                 uniquingKeysWith: { first, _ in first })
        var result = [Question]()
        var used = Set<String>()
        for pair in pairs.shuffled().sorted(by: { $0.priority > $1.priority }) {
            let key = SaveVocabulary.key(pair.prompt)
            guard used.insert(key).inserted else { continue }
            let valid = Set((known[key] ?? []).map { SaveVocabulary.key($0.answer) })
            guard answers.count - valid.count >= 3 else { continue }
            let wrong = answers.filter { !valid.contains($0.key) }.values.shuffled().prefix(3)
            result.append(Question(id: pair.id, prompt: pair.prompt, answer: pair.answer,
                                   choices: ([pair.answer] + wrong).shuffled()))
            if result.count == max(1, min(10, limit)) { break }
        }
        questions = result
    }

    mutating func choose(_ value: String) {
        guard let current, selected == nil, current.choices.contains(value) else { return }
        selected = value
        if value != current.answer { mistakes.append(current) }
    }

    mutating func advance() {
        guard selected != nil else { return }
        index += 1
        selected = nil
    }
}
