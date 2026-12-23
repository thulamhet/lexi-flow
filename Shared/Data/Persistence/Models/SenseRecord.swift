import Foundation
import SwiftData

@Model final class SenseRecord {
    var id = UUID()
    var entryID = UUID()
    var part = ""
    var meaning = ""
    var manuallyEdited: Bool?
    var payload = Data()
    var updated = Date()

    init(_ value: Explanation, entryID: UUID, payload: Data) {
        self.entryID = entryID
        part = SaveVocabulary.key(value.partOfSpeech)
        meaning = SaveVocabulary.key(value.meaningVI)
        self.payload = payload
    }
}
