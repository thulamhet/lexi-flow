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
