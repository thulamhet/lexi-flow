import Foundation

struct Collocation: Identifiable, Sendable {
    let phrase: String
    let hint: String
    let context: String
    let alternatives: [String]
    var id: String { Self.key(phrase) }

    init(_ phrase: String, _ hint: String, _ context: String = "", _ alternatives: [String] = []) {
        self.phrase = phrase
        self.hint = hint
        self.context = context
        self.alternatives = alternatives
    }

    static func key(_ phrase: String) -> String {
        SaveVocabulary.key(phrase.replacingOccurrences(of: "’", with: "'"))
    }

    var firstWord: String { String(phrase.prefix { !$0.isWhitespace }) }
    var example: String { context.replacingOccurrences(of: "___", with: phrase) }
    var pattern: String {
        phrase.split(separator: " ").map { String($0.prefix(1)) + String(repeating: "_", count: $0.count - 1) }
            .joined(separator: " ")
    }

    static func personal(_ items: [VocabularySense]) -> [Collocation] {
        var seen = Set<String>()
        var result = [Collocation]()
        for item in items {
            let explanation = item.explanation
            for value in explanation.collocations + [item.entry.lemma] {
                let words = value.split(whereSeparator: \.isWhitespace)
                let phrase = words.joined(separator: " ")
                guard words.count >= 2, phrase.count <= 150, seen.insert(key(phrase)).inserted else { continue }
                if let match = examples.first(where: { $0.id == key(phrase) }) {
                    result.append(match)
                } else {
                    let hint = key(phrase) == key(item.entry.lemma) ? explanation.meaningVI :
                        "Từ gốc · \(item.entry.lemma) (\(explanation.meaningVI))"
                    result.append(Collocation(phrase, hint))
                }
            }
        }
        return result
    }

    static let examples: [Collocation] = [
        .init("make progress", "tiến bộ", "You can ___ by practising every day.", ["do", "take", "perform"]),
        .init("steady progress", "tiến bộ đều đặn", "She is making ___ in English."),
        .init("significant progress", "tiến bộ đáng kể", "We have made ___ this month."),
        .init("track progress", "theo dõi tiến độ", "We use a weekly chart to ___.", ["do", "take", "earn"]),
        .init("make a decision", "đưa ra quyết định", "We need to ___ by Friday.", ["do", "build", "perform"]),
        .init("take responsibility", "chịu trách nhiệm", "You should ___ for your actions.", ["do", "make", "commit"]),
        .init("pay attention", "chú ý", "Please ___ to the instructions.", ["spend", "do", "take"]),
        .init("meet a deadline", "hoàn thành đúng hạn", "We worked late to ___.", ["earn", "do", "win"]),
        .init("raise awareness", "nâng cao nhận thức", "The campaign aims to ___ of air pollution.", ["rise", "lift", "do"]),
        .init("draw a conclusion", "rút ra kết luận", "We need more evidence to ___.", ["do", "take", "collect"]),
        .init("solve a problem", "giải quyết vấn đề", "A fresh perspective can help us ___.", ["reply", "release", "finish"]),
        .init("gain experience", "tích lũy kinh nghiệm", "Volunteering is a good way to ___.", ["do", "make", "win"]),
        .init("keep a promise", "giữ lời hứa", "It takes effort to ___ when circumstances change.", ["do", "pay", "perform"]),
        .init("break a habit", "từ bỏ một thói quen", "It can take months to ___.", ["split", "crack", "tear"]),
        .init("take a break", "nghỉ giải lao", "Let's ___ after this meeting.", ["do", "build", "spend"]),
        .init("catch a cold", "bị cảm lạnh", "You can ___ from someone who is sick.", ["receive", "make", "collect"]),
        .init("save time", "tiết kiệm thời gian", "Keyboard shortcuts can help you ___.", ["do", "bring", "pay"]),
        .init("do research", "nghiên cứu", "Students must ___ before writing the report.", ["make", "take", "build"]),
        .init("face a challenge", "đối mặt với thử thách", "Every new team will ___ at some point.", ["front", "stand", "look"]),
        .init("reach an agreement", "đạt được thỏa thuận", "Both sides hope to ___ soon.", ["arrive", "do", "settle"]),
        .init("play a role", "đóng vai trò", "Small changes can ___ in reducing waste.", ["do", "give", "work"]),
        .init("set a goal", "đặt mục tiêu", "At the start of each month, I ___ for myself.", ["do", "place", "put"]),
        .init("make an effort", "nỗ lực", "We should ___ to speak English every day.", ["do", "take", "give"]),
        .init("heavy rain", "mưa lớn", "The match was postponed because of ___."),
        .init("strong evidence", "bằng chứng thuyết phục", "Researchers found ___ to support the theory.")
    ]
}

struct CollocationPractice {
    enum Mode: String, CaseIterable {
        case verb = "Chọn động từ"
        case phrase = "Điền cả cụm"
    }

    struct Question {
        let item: Collocation
        let answer: String
        let prompt: String
        let choices: [String]
    }

    let mode: Mode
    let questions: [Question]
    private(set) var index = 0
    private(set) var correct: Bool?
    private(set) var missed = [Collocation]()
    var current: Question? { questions.indices.contains(index) ? questions[index] : nil }

    init(_ cards: [Collocation], mode: Mode) {
        self.mode = mode
        questions = cards.filter { mode == .phrase || !$0.alternatives.isEmpty }.shuffled().prefix(10).map { item in
            let verb = mode == .verb
            let replacement = verb ? "___" + item.phrase.dropFirst(item.firstWord.count) : "___"
            return Question(item: item, answer: verb ? item.firstWord : item.phrase,
                            prompt: item.context.replacingOccurrences(of: "___", with: replacement),
                            choices: verb ? ([item.firstWord] + item.alternatives).shuffled() : [])
        }
    }

    mutating func check(_ response: String) {
        guard let current, correct == nil, !Collocation.key(response).isEmpty else { return }
        let match = Collocation.key(response) == Collocation.key(current.answer)
        correct = match
        if !match { missed.append(current.item) }
    }

    mutating func advance() {
        guard correct != nil else { return }
        index += 1
        correct = nil
    }
}
