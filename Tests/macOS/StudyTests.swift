import Foundation
import Testing
@testable import LexiFlow

@Test func recallTracksSeparateMeaningsAndStopsAtEnd() {
    let entry = VocabularyEntry(id: UUID(), lemma: "bank", favorite: false, created: Date(), updated: Date())
    let word = DictionaryEntry(lemma: "bank", part: "noun", ipa: "", meanings: ["bờ", "ngân hàng"], definitions: [])
    let cards = word.meanings.map { VocabularySense(id: UUID(), entry: entry, explanation: word.card($0), contexts: []) }
    var session = StudySession(cards)
    #expect(session.matches(" BANK. "))
    #expect(!session.matches("banks"))
    session.advance(remembered: false)
    #expect(session.current?.id == cards.last?.id)
    session.advance(remembered: true)
    session.advance(remembered: true)
    #expect(session.current == nil)
    #expect(session.correct == 1)
    #expect(session.missed.map(\.id) == [cards[0].id])
}
