import Foundation
import SwiftData

@Model final class EntryRecord {
    var id = UUID()
    var lemma = ""
    var key = ""
    var favorite = false
    var created = Date()
    var updated = Date()

    init(_ lemma: String) {
        self.lemma = lemma
        key = SaveVocabulary.key(lemma)
    }
}
