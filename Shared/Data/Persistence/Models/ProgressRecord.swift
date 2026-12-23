import Foundation
import SwiftData

@Model final class ProgressRecord {
    var senseID = UUID()
    var payload = Data()

    init(_ id: UUID) { senseID = id }

    func decode() throws -> ReviewState {
        try JSONDecoder().decode(ReviewState.self, from: payload)
    }
}
