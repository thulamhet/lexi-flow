import Foundation

struct ReviewSnapshot: Codable, Equatable {
    static let kind = "LexiFlowReview"
    static let group = "group.com.nguyencongthu.lexiflow.ios"
    static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("reviews.json")
    }

    let fresh: Int
    let dates: [Date]

    init(_ reviews: [Date?]) {
        dates = reviews.compactMap { $0 }.sorted()
        fresh = reviews.count - dates.count
    }

    func due(at date: Date) -> Int {
        dates.firstIndex { $0 > date } ?? dates.count
    }
}
