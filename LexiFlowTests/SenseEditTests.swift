import Foundation
import Testing
@testable import LexiFlow

private let bank = DictionaryEntry(lemma: "bank", part: "noun", ipa: "/bæŋk/", meanings: ["bờ", "ngân hàng"], definitions: [])

@Test func editValidatesOfflineFieldsAndPreservesMetadata() throws {
    let original = bank.card("bờ")
    var edit = SenseEdit(original)
    edit.meaning = " ... "
    #expect(throws: SenseEditError.emptyMeaning) { try edit.applying(to: original) }
    edit.meaning = "  bờ sông "
    edit.translation = "Chúng tôi đi dọc bờ sông."
    #expect(throws: SenseEditError.orphanTranslation) { try edit.applying(to: original) }
    edit.example = "We walked along the river bank."
    edit.topics = "Nature, Environment, nature, "
    let value = try edit.applying(to: original)
    #expect(value.meaningVI == "bờ sông")
    #expect(value.topics == ["Nature", "Environment"])
    #expect(value.phonetic == original.phonetic)
    #expect(value.exampleTranslation == edit.translation)
}
