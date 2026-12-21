import Testing
@testable import LexiFlow

@Test func validateSelection() {
    #expect(CaptureSelectedText.validate("  well-being  ") == "well-being")
    #expect(CaptureSelectedText.validate("take part in") == "take part in")
    for input in [" ", "123", "a@b.com", "https://example.org", String(repeating: "x", count: 151)] {
        #expect(CaptureSelectedText.validate(input) == nil)
    }
}
