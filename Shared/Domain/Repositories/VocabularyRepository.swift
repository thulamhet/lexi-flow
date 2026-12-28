import Foundation

protocol VocabularyRepository: Sendable {
    func save(_ explanation: Explanation, selection: CapturedText) async throws
    func saveAll(_ values: [Explanation], selection: CapturedText) async throws
    func edit(senseID: UUID, changes: SenseEdit) async throws
    func saved(lemmas: [String]) async throws -> [SavedMeaning]
    func all() async throws -> [VocabularySense]
    func setFavorite(_ favorite: Bool, entryID: UUID) async throws
    func delete(senseID: UUID) async throws
}
