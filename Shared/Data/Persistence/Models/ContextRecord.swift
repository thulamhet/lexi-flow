import Foundation
import SwiftData

@Model final class ContextRecord {
    var id = UUID()
    var senseID = UUID()
    var text = ""
    var sentence: String?
    var application = ""
    var capturedAt = Date()

    init(_ selection: CapturedText, senseID: UUID) {
        self.senseID = senseID
        text = selection.text
        sentence = selection.sentence
        application = selection.source
        capturedAt = selection.capturedAt
    }
}
