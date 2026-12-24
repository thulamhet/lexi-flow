import Foundation
import Testing
#if os(iOS)
@testable import LexiFlowiOS
#else
@testable import LexiFlow
#endif

private func card(_ word: String, _ meaning: String) -> VocabularySense {
    let entry = VocabularyEntry(id: UUID(), lemma: word, favorite: false, created: .now, updated: .now)
    let value = DictionaryEntry(lemma: word, part: "", ipa: "", meanings: [meaning], definitions: [])
    return VocabularySense(id: UUID(), entry: entry, explanation: value.card(meaning), contexts: [])
}

private let deck = [card("bank", "bờ"), card("BANK", "ngân hàng"), card("shore", "bờ"),
                    card("sea", "biển"), card("lake", "hồ"), card("wind", "gió")]

@Test func quizAvoidsOtherCorrectAnswersInBothDirections() throws {
    for direction in VocabularyQuiz.Direction.allCases {
        let quiz = VocabularyQuiz(items: deck, direction: direction)
        #expect(quiz.questions.count == 5)
        for question in quiz.questions {
            #expect(Set(question.choices.map(SaveVocabulary.key)).count == 4)
            let valid = deck.filter {
                SaveVocabulary.key(direction == .english ? $0.entry.lemma : $0.explanation.meaningVI) == SaveVocabulary.key(question.prompt)
            }.map { SaveVocabulary.key(direction == .english ? $0.explanation.meaningVI : $0.entry.lemma) }
            #expect(question.choices.filter { valid.contains(SaveVocabulary.key($0)) } == [question.answer])
        }
    }
}

@Test func quizScoresEachQuestionOnceAndTracksMisses() throws {
    var quiz = VocabularyQuiz(items: deck, direction: .english)
    quiz.advance()
    quiz.choose("unknown")
    #expect(quiz.index == 0 && quiz.selected == nil)
    let first = try #require(quiz.current)
    quiz.choose(try #require(first.choices.first { $0 != first.answer }))
    quiz.choose(first.answer)
    #expect(quiz.score == 0)
    quiz.advance()
    while let current = quiz.current {
        quiz.choose(current.answer)
        quiz.advance()
    }
    #expect(quiz.score == quiz.questions.count - 1)
    #expect(quiz.mistakes.map(\.id) == [first.id])
}

@Test func quizPrioritizesRelearningAndRequiresEnoughChoices() {
    #expect(VocabularyQuiz(items: Array(deck.prefix(3)), direction: .english).questions.isEmpty)
    var cards = (0..<15).map { card("word \($0)", "nghĩa \($0)") }
    let id = cards[14].id
    cards[14].review = ReviewState(senseID: id, lastReview: .now, due: .distantFuture, stability: 1,
                                   difficulty: 8, phase: .relearning, count: 2)
    let quiz = VocabularyQuiz(items: cards, direction: .english)
    #expect(quiz.questions.count == 10)
    #expect(quiz.current?.id == id)
}
