import Foundation
import Testing
@testable import LexiFlow

@Test func normalizeWithoutLosingVietnameseTones() {
    #expect(SaveVocabulary.key("  Take   into ACCOUNT. ") == "take into account")
    #expect(SaveVocabulary.key("bờ") != SaveVocabulary.key("bơ"))
}
