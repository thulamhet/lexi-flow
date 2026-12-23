import Foundation
import Testing
#if os(iOS)
@testable import LexiFlowiOS
#else
@testable import LexiFlow
#endif

private func source(_ text: String, _ sentence: String?) -> SourceContext {
    SourceContext(id: UUID(), selectedText: text, application: "Test", sentence: sentence, capturedAt: Date())
}

@Test func clozePreservesStudy4Sentence() throws {
    let sentence = "For a start, the 'bottle' itself is more reminiscent of a beach-stranded jellyfish in appearance than a conventional water bottle."
    let exercise = try #require(ClozeExercise(contexts: [source("jellyfish", sentence)]))
    #expect(exercise.prompt == sentence.replacingOccurrences(of: "jellyfish", with: "______"))
    #expect(exercise.sentence == sentence)
    #expect(exercise.matches(" JELLYFISH "))
    #expect(!exercise.matches("jelly fish"))
    #expect(!exercise.matches(""))
}

@Test func clozeUsesSelectedInflectionAndMasksEveryWholeOccurrence() throws {
    let exercise = try #require(ClozeExercise(contexts: [
        source("charged", nil), source("charged", "They discharged him."),
        source("charged", "Charged twice, she was charged again.")
    ]))
    #expect(exercise.prompt == "______ twice, she was ______ again.")
    #expect(exercise.matches("charged"))
    #expect(!exercise.matches("charge"))
}

@Test func clozeNormalizesPhraseAndEscapesLiteralCharacters() throws {
    let exercise = try #require(ClozeExercise(contexts: [
        source("one's   mind", "It can change one’s\u{a0}mind.")
    ]))
    #expect(exercise.prompt == "It can change ______.")
    #expect(exercise.matches("ONE'S mind"))
    #expect(ClozeExercise(contexts: [source("C++", "I use C++.")])?.prompt == "I use ______.")
}

@Test func clozeRequiresMeaningfulContextAndWordBoundaries() {
    #expect(ClozeExercise(contexts: [source("art", "Start here."), source("art", "Art!"),
                                     source("art", nil), source("", "No selection.")]) == nil)
}
