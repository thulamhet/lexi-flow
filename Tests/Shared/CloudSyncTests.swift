import SwiftData
import CloudKit
import Testing
#if os(iOS)
@testable import LexiFlowiOS
#else
@testable import LexiFlow
#endif

#if CLOUDKIT_LIVE_TEST
@Test func privateCloudRoundTrip() async throws {
    try #require(LibrarySync.available)
    let container = CKContainer(identifier: LibrarySync.identifier)
    let status = try await container.accountStatus()
    try #require(status == .available)
    let database = container.privateCloudDatabase
    let zone = CKRecordZone(zoneName: "LexiFlowProbe-" + UUID().uuidString)
    let id = CKRecord.ID(recordName: UUID().uuidString, zoneID: zone.zoneID)
    let record = CKRecord(recordType: "LexiFlowProbe", recordID: id)
    record["value"] = "synthetic"
    _ = try await database.save(zone)
    do {
        _ = try await database.save(record)
        let fetched = try await database.record(for: id)
        #expect(fetched["value"] as? String == "synthetic")
    } catch {
        _ = try await database.deleteRecordZone(withID: zone.zoneID)
        throw error
    }
    _ = try await database.deleteRecordZone(withID: zone.zoneID)
}
#endif

@MainActor @Test func cloudStatusSeparatesOverlappingOperationsAndFailures() throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let status = CloudSyncStatus(defaults: defaults)
    let upload = UUID(), download = UUID()
    let date = Date(timeIntervalSince1970: 123456)
    status.update(.upload, id: upload, end: nil, failure: nil)
    status.update(.download, id: download, end: nil, failure: nil)
    status.update(.upload, id: upload, end: date, failure: "Offline")
    #expect(status.status.contains("Tải về"))
    status.update(.download, id: download, end: date, failure: nil)
    #expect(status.errors.count == 1)
    #expect(status.lastExport == nil)
    #expect(CloudSyncStatus(defaults: defaults).lastImport == date)
    status.update(.upload, id: UUID(), end: date, failure: nil)
    #expect(status.errors.isEmpty)
    #expect(CloudSyncStatus(defaults: defaults).lastExport == date)
}

#if CLOUDKIT_LIVE_TEST

@MainActor @Test func swiftDataExportImportAndRemoval() async throws {
    try #require(LibrarySync.available)
    let cloud = CKContainer(identifier: LibrarySync.identifier)
    try #require(try await cloud.accountStatus() == .available)
    let database = cloud.privateCloudDatabase
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let marker = "lexiflow-probe-" + UUID().uuidString
    let id = try await exportProbe(folder: folder, marker: marker, database: database)
    do {
        let store = try await importAndDeleteProbe(folder: folder, marker: marker)
        defer { withExtendedLifetime(store) {} }
        for _ in 0..<24 {
            try await Task.sleep(for: .seconds(5))
            do { _ = try await database.record(for: id) }
            catch let error as CKError where error.code == .unknownItem { return }
        }
    } catch {
        _ = try await database.deleteRecord(withID: id)
        throw error
    }
    _ = try await database.deleteRecord(withID: id)
    Issue.record("The synthetic entry was still present after the deletion timeout.")
}

#endif

#if CLOUDKIT_LIVE_TEST || CLOUDKIT_PAIR_TEST
private enum ProbeError: Error { case importTimedOut, deletionTimedOut }

@MainActor private func importAndDeleteProbe(folder: URL, marker: String, requireFavorite: Bool = false) async throws -> ModelContainer {
    let config = ModelConfiguration(url: folder.appendingPathComponent("Fresh.store"),
                                    cloudKitDatabase: .private(LibrarySync.identifier))
    let store = try LocalVocabulary.makeContainer(configuration: config)
    let request = FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.lemma == marker })
    for _ in 0..<60 {
        try await Task.sleep(for: .seconds(3))
        let db = ModelContext(store)
        if let imported = try db.fetch(request).first, !requireFavorite || imported.favorite {
            db.delete(imported)
            try db.save()
            return store
        }
    }
    throw ProbeError.importTimedOut
}

@MainActor private func exportProbe(folder: URL, marker: String, database: CKDatabase) async throws -> CKRecord.ID {
    let config = ModelConfiguration(url: folder.appendingPathComponent("Probe.store"),
                                    cloudKitDatabase: .private(LibrarySync.identifier))
    let store = try LocalVocabulary.makeContainer(configuration: config)
    let db = ModelContext(store)
    let entry = EntryRecord(marker)
    db.insert(entry)
    try db.save()
    var exported: CKRecord.ID?
    do {
        var tokens = [CKRecordZone.ID: CKServerChangeToken]()
        for _ in 0..<24 {
            try await Task.sleep(for: .seconds(5))
            for zone in try await database.allRecordZones() where zone.capabilities.contains(.fetchChanges)
                && !zone.zoneID.zoneName.hasPrefix("LexiFlowProbe-") {
                let batch = try await database.recordZoneChanges(inZoneWith: zone.zoneID,
                    since: tokens[zone.zoneID], desiredKeys: ["CD_lemma"])
                tokens[zone.zoneID] = batch.changeToken
                for (id, result) in batch.modificationResultsByID {
                    if try result.get().record["CD_lemma"] as? String == marker { exported = id }
                }
            }
            if exported != nil { break }
        }
        return try #require(exported)
    } catch {
        db.delete(entry)
        try db.save()
        throw error
    }
}
#endif

@Test func independentSavesShareContextsRatingsAndEditsWithoutRemovingSourceRows() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("Duplicate.store")
    let store = try LocalVocabulary.makeContainer(configuration: ModelConfiguration(url: url, cloudKitDatabase: .none))
    let db = ModelContext(store)
    let word = DictionaryEntry(lemma: "bank", part: "noun", ipa: "", meanings: [], definitions: [])
    let now = Date(timeIntervalSince1970: 100000)
    var ids = [UUID]()
    for n in 0...1 {
        let entry = EntryRecord(n == 0 ? "Bank" : "bank")
        entry.favorite = n == 1
        db.insert(entry)
        let value = word.card(n == 0 ? "bờ" : "Bờ.")
        let sense = SenseRecord(value, entryID: entry.id, payload: try JSONEncoder().encode(value))
        db.insert(sense)
        ids.append(sense.id)
        for sentence in ["river bank", "bank \(n)"] {
            db.insert(ContextRecord(CapturedText(text: "bank", source: "test", method: .accessibility,
                                                sentence: sentence), senseID: sense.id))
        }
        let state = try SwiftFSRSScheduler().schedule(sense.id, previous: nil, rating: .good, at: now)
        db.insert(ReviewRecord(state, previous: nil, rating: .good))
    }
    try db.save()
    let repo = LocalVocabulary(url: url, replayReviews: true)
    let cards = try await repo.all()
    #expect(cards.count == 1)
    let card = try #require(cards.first)
    #expect(card.id.uuidString == ids.map(\.uuidString).min())
    #expect(card.entry.favorite)
    #expect(card.contexts.count == 3)
    #expect(card.review?.count == 2)
    #expect(try await repo.saved(lemmas: ["BANK"]).count == 1)
    #expect(try await repo.activity(calendar: .current).counts(on: now) == .init(newWords: 1, reviews: 2))
    let due = try #require(card.review?.due)
    let next = try await repo.submit(senseID: card.id, expectedCount: 2, rating: .easy, at: due)
    #expect(next.count == 3)
    try await repo.setFavorite(false, entryID: card.entry.id)
    var edit = SenseEdit(card.explanation)
    edit.meaning = "bờ sông"
    try await repo.edit(senseID: card.id, changes: edit)
    let selection = CapturedText(text: "bank", source: "test", method: .accessibility, sentence: "river bank")
    try await repo.save(word.card("bờ sông"), selection: selection)
    try await repo.save(word.card("ngân hàng"), selection: selection)
    let reopened = LocalVocabulary(url: url, replayReviews: true)
    let edited = try await reopened.all()
    #expect(edited.count == 2)
    #expect(edited.allSatisfy { !$0.entry.favorite && $0.entry.id == card.entry.id })
    #expect(edited.first { $0.id == card.id }?.review == next)
    #expect(try await reopened.history(senseID: card.id).count == 3)
    #expect(try ModelContext(store).fetchCount(FetchDescriptor<SenseRecord>()) == 3)
    try await reopened.delete(senseID: card.id)
    #expect(try await reopened.all().map(\.explanation.meaningVI) == ["ngân hàng"])
    #expect(try ModelContext(store).fetchCount(FetchDescriptor<ReviewRecord>()) == 0)
}

#if CLOUDKIT_PAIR_TEST
@MainActor @Test func pairedLibraryRoundTrip() async throws {
    let container = CKContainer(identifier: LibrarySync.identifier)
    try #require(try await container.accountStatus() == .available)
    let database = container.privateCloudDatabase
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let prefix = "LexiFlowPair-"
    #if os(macOS)
    let token = UUID().uuidString
    let zone = CKRecordZone(zoneName: prefix + token)
    let marker = "lexiflow-probe-" + token
    let id = try await exportProbe(folder: folder, marker: marker, database: database)
    do {
        _ = try await database.save(zone)
        var received = false
        for _ in 0..<60 {
            try await Task.sleep(for: .seconds(3))
            let record = try await database.record(for: id)
            if (record["CD_favorite"] as? NSNumber)?.boolValue == true {
                received = true
                break
            }
        }
        #expect(received)
        _ = try await database.deleteRecordZone(withID: zone.zoneID)
        let store = try await importAndDeleteProbe(folder: folder, marker: marker, requireFavorite: true)
        defer { withExtendedLifetime(store) {} }
        for _ in 0..<60 {
            try await Task.sleep(for: .seconds(3))
            do { _ = try await database.record(for: id) }
            catch let error as CKError where error.code == .unknownItem { return }
        }
        throw ProbeError.deletionTimedOut
    } catch {
        _ = try? await database.deleteRecordZone(withID: zone.zoneID)
        _ = try? await database.deleteRecord(withID: id)
        throw error
    }
    #else
    for _ in 0..<60 {
        let zones = try await database.allRecordZones().filter { $0.zoneID.zoneName.hasPrefix(prefix) }
        if let zone = zones.first {
            try #require(zones.count == 1)
            let token = try #require(UUID(uuidString: String(zone.zoneID.zoneName.dropFirst(prefix.count))))
            let marker = "lexiflow-probe-" + token.uuidString
            let config = ModelConfiguration(url: folder.appendingPathComponent("Phone.store"),
                                            cloudKitDatabase: .private(LibrarySync.identifier))
            let store = try LocalVocabulary.makeContainer(configuration: config)
            let request = FetchDescriptor<EntryRecord>(predicate: #Predicate { $0.lemma == marker })
            var changed = false
            for _ in 0..<60 {
                try await Task.sleep(for: .seconds(3))
                let db = ModelContext(store)
                if let row = try db.fetch(request).first {
                    if !changed {
                        row.favorite = true
                        try db.save()
                        changed = true
                    }
                } else if changed { return }
                if changed, !(try await database.allRecordZones()).contains(where: { $0.zoneID == zone.zoneID }) { return }
            }
            break
        }
        try await Task.sleep(for: .seconds(3))
    }
    throw ProbeError.importTimedOut
    #endif
}
#endif

@Test func independentOfflineRatingsConvergeAfterOppositeImportOrders() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let urls = ["Mac.store", "Phone.store"].map { root.appendingPathComponent($0) }
    let repositories = urls.map { LocalVocabulary(url: $0, replayReviews: true) }
    let word = DictionaryEntry(lemma: "bank", part: "noun", ipa: "", meanings: ["bờ"], definitions: [])
    let date = Date(timeIntervalSince1970: 1700000000)
    let grades: [ReviewRating] = [.again, .easy]
    var cards = [VocabularySense]()
    var events = [ReviewEvent]()
    for (i, repo) in repositories.enumerated() {
        let source = CapturedText(text: "bank", source: "test", method: .accessibility, sentence: "River bank \(i).")
        try await repo.save(word.card("bờ"), selection: source)
        let card = try #require(try await repo.all().first)
        _ = try await repo.submit(senseID: card.id, expectedCount: 0, rating: grades[i], at: date)
        cards.append(try #require(try await repo.all().first))
        events.append(try #require(try await repo.history(senseID: card.id).first))
    }
    var states = [ReviewState]()
    for (i, url) in urls.enumerated() {
        let remote = cards[1-i]
        let event = events[1-i]
        let store = try LocalVocabulary.makeContainer(configuration: ModelConfiguration(url: url, cloudKitDatabase: .none))
        let db = ModelContext(store)
        let entry = EntryRecord(remote.entry.lemma)
        entry.id = remote.entry.id
        let sense = SenseRecord(remote.explanation, entryID: entry.id, payload: try JSONEncoder().encode(remote.explanation))
        sense.id = remote.id
        let source = try #require(remote.contexts.first)
        let text = CapturedText(text: source.selectedText, source: source.application, method: .accessibility, sentence: source.sentence)
        let review = ReviewRecord(try #require(remote.review), previous: nil, rating: event.rating)
        review.id = event.id
        db.insert(review)
        try db.save()
        db.insert(entry)
        db.insert(sense)
        db.insert(ContextRecord(text, senseID: remote.id))
        try db.save()
        let repo = LocalVocabulary(url: url, replayReviews: true)
        let merged = try await repo.all()
        #expect(merged.count == 1)
        let card = try #require(merged.first)
        #expect(card.contexts.count == 2)
        let history = try await repo.history(senseID: card.id)
        #expect(Set(history.map(\.id)) == Set(events.map(\.id)))
        #expect(card.review?.count == 2)
        #expect(try await repo.activity(calendar: .current).counts(on: date) == .init(newWords: 1, reviews: 2))
        states.append(try #require(card.review))
    }
    #expect(states.first == states.last)
}
