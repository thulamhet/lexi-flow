import SwiftUI

@MainActor @Observable final class LibraryViewModel {
    private let repository: any VocabularyRepository & ReviewRepository
    private var revision = 0
    private(set) var savedRevision = 0

    func saved(lemmas: [String]) async throws -> [SavedMeaning] {
        try await repository.saved(lemmas: lemmas)
    }

    private(set) var activity: StudyActivity?
    private(set) var items = [VocabularySense]()
    private(set) var loading = false
    var failure: String?

    init(repository: any VocabularyRepository & ReviewRepository) { self.repository = repository }

    func save(_ value: Explanation, selection: CapturedText) async throws {
        try await SaveVocabulary(repository: repository)(value, selection: selection)
        if revision > 0 { await refresh() } else { savedRevision += 1 }
    }

    func saveDictionary(_ entry: DictionaryEntry, meaning: String, selection: CapturedText) async throws {
        try await SaveVocabulary(repository: repository).saveDictionary(entry, meaning: meaning, selection: selection)
        if revision > 0 { await refresh() } else { savedRevision += 1 }
    }

    func refreshAfterImport() async {
        activity = nil
        await refresh()
    }

    func refresh() async {
        revision += 1
        let request = revision
        loading = true
        defer { if request == revision { loading = false } }
        do {
            let results = try await repository.all()
            guard request == revision else { return }
            items = results
            savedRevision += 1
            failure = nil
            let calendar = Calendar.current
            if activity?.calendar != calendar {
                let summary = try? await repository.activity(calendar: calendar)
                if request == revision { activity = summary }
            }
        } catch {
            if request == revision { failure = "Không thể đọc thư viện." }
        }
    }

    var scheduler: any ReviewScheduler { repository.scheduler }

    private(set) var reviewing = false

    func rate(_ card: VocabularySense, _ rating: ReviewRating) async throws {
        guard !reviewing else { throw ReviewError.stale }
        reviewing = true
        defer { reviewing = false }
        do {
            let next = try await SubmitReview(repository: repository)(card, rating: rating, at: Date())
            if loading || activity?.calendar != Calendar.current {
                activity = nil
                await refresh()
            } else if let index = items.firstIndex(where: { $0.id == card.id }) {
                items[index].review = next
                activity?.record(entryID: card.entry.id, at: next.lastReview)
                savedRevision += 1
            }
        } catch {
            await refresh()
            throw error
        }
    }

    func history(_ id: UUID) async throws -> [ReviewEvent] {
        try await repository.history(senseID: id)
    }

    func edit(_ id: UUID, changes: SenseEdit) async throws {
        try await repository.edit(senseID: id, changes: changes)
        await refresh()
    }

    func toggle(_ entry: VocabularyEntry) async {
        do {
            try await repository.setFavorite(!entry.favorite, entryID: entry.id)
            await refresh()
        } catch { failure = "Không thể cập nhật mục yêu thích." }
    }

    func delete(_ sense: VocabularySense) async {
        do {
            try await repository.delete(senseID: sense.id)
            activity = nil
            await refresh()
        } catch { failure = "Không thể xóa nghĩa này." }
    }
}
