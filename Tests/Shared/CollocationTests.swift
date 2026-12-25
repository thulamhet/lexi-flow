import Foundation
import Testing
#if os(iOS)
@testable import LexiFlowiOS
#else
@testable import LexiFlow
#endif

@Test func verbExercisesHaveOneAnswerAndRevealTheFullSentence() {
    let examples = Collocation.examples
    #expect(Set(examples.map(\.id)).count == examples.count)
    for item in examples {
        #expect(item.example.contains(item.phrase))
        let practice = CollocationPractice([item], mode: .verb)
        if item.alternatives.isEmpty {
            #expect(practice.questions.isEmpty)
        } else if let q = practice.current {
            #expect(q.choices.count == 4 && Set(q.choices).count == 4)
            #expect(q.choices.contains(q.answer))
            #expect(q.prompt.replacingOccurrences(of: "___", with: q.answer) == item.example)
        } else { Issue.record("Missing verb question") }
    }
}

@Test func personalCollocationsUseSavedPhrasesWithoutDuplicates() throws {
    let word = DictionaryEntry(lemma: "progress", part: "noun", ipa: "", meanings: ["tiến bộ"], definitions: [])
    var draft = SenseEdit(word.card("tiến bộ"))
    draft.phrases = "make progress\n rapid progress\nprogress"
    let card = VocabularySense(id: UUID(), entry: VocabularyEntry(id: UUID(), lemma: word.lemma,
        favorite: false, created: .now, updated: .now), explanation: try draft.applying(to: word.card("tiến bộ")), contexts: [])
    let cards = Collocation.personal([card, card])
    #expect(cards.map(\.phrase) == ["make progress", "rapid progress"])
    #expect(CollocationPractice(cards, mode: .verb).questions.count == 1)
    var round = CollocationPractice([try #require(cards.last)], mode: .phrase)
    round.advance()
    round.check(" ")
    #expect(round.current?.item.pattern == "r____ p_______")
    round.check("make progress")
    round.check("rapid progress")
    round.advance()
    #expect(round.current == nil && round.missed.count == 1)
    var retry = CollocationPractice(round.missed, mode: .phrase)
    retry.check("  Rapid   progress! ")
    #expect(retry.correct == true)
    #expect(CollocationPractice(Collocation.examples, mode: .phrase).questions.count == 10)
}
