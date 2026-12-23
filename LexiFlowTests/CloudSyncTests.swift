import CloudKit
import Testing
@testable import LexiFlow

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
