import CloudKit
import CoreData
import Observation

@MainActor @Observable final class CloudSyncStatus {
    enum Operation: String, CaseIterable, Sendable {
        case setup = "Thiết lập"
        case download = "Tải về"
        case upload = "Tải lên"

        init(_ type: NSPersistentCloudKitContainer.EventType) {
            switch type {
            case .import: self = .download
            case .export: self = .upload
            default: self = .setup
            }
        }
    }

    private let defaults: UserDefaults
    private var active = [UUID: Operation]()
    private var failures = [Operation: String]()
    private(set) var lastImport: Date?
    private(set) var lastExport: Date?
    private(set) var account = "Chưa kiểm tra"
    private(set) var checking = false
    private var generation = 0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        lastImport = defaults.object(forKey: "lastCloudImport") as? Date
        lastExport = defaults.object(forKey: "lastCloudExport") as? Date
    }

    var status: String {
        let running = Operation.allCases.filter { active.values.contains($0) }
        if !running.isEmpty { return running.map(\.rawValue).joined(separator: ", ") + "…" }
        if !failures.isEmpty { return "Có lỗi đồng bộ" }
        return lastImport == nil && lastExport == nil ? "Đang chờ đồng bộ" : "Không có tác vụ đang chạy"
    }

    var errors: [String] {
        Operation.allCases.compactMap { operation in
            failures[operation].map { operation.rawValue + " thất bại. " + $0 }
        }
    }

    func update(_ operation: Operation, id: UUID, end: Date?, failure: String?) {
        guard let end else { active[id] = operation; return }
        active[id] = nil
        failures[operation] = failure
        guard failure == nil else { return }
        switch operation {
        case .download:
            lastImport = max(end, lastImport ?? .distantPast)
            defaults.set(lastImport, forKey: "lastCloudImport")
        case .upload:
            lastExport = max(end, lastExport ?? .distantPast)
            defaults.set(lastExport, forKey: "lastCloudExport")
        case .setup: break
        }
    }

    func accountChanged() async {
        generation += 1
        checking = false
        lastImport = nil
        lastExport = nil
        defaults.removeObject(forKey: "lastCloudImport")
        defaults.removeObject(forKey: "lastCloudExport")
        active.removeAll()
        failures.removeAll()
        await checkAccount()
    }

    func checkAccount() async {
        guard LibrarySync.available, !checking else { return }
        checking = true
        let request = generation
        let message: String
        do {
            let status = try await CKContainer(identifier: LibrarySync.identifier).accountStatus()
            switch status {
            case .available: message = "Đã đăng nhập"
            case .noAccount: message = "Chưa đăng nhập iCloud"
            case .restricted: message = "Quyền truy cập bị hạn chế"
            case .temporarilyUnavailable: message = "Tạm thời không khả dụng"
            default: message = "Chưa xác định được tài khoản"
            }
        } catch {
            message = error.localizedDescription
        }
        guard request == generation else { return }
        account = message
        checking = false
    }
}

@MainActor final class LibraryObserver: NSObject {
    let library: LibraryViewModel
    let cloud: CloudSyncStatus

    init(library: LibraryViewModel, cloud: CloudSyncStatus) {
        self.library = library
        self.cloud = cloud
        super.init()
        guard LibrarySync.available, NSClassFromString("XCTestCase") == nil else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(accountChanged),
            name: .CKAccountChanged, object: nil)
        guard LibrarySync.enabled else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(cloudEvent),
            name: NSPersistentCloudKitContainer.eventChangedNotification, object: nil)

    }

    @objc nonisolated private func accountChanged(_ notification: Notification) {
        Task { @MainActor in await cloud.accountChanged() }
    }

    @objc nonisolated private func cloudEvent(_ notification: Notification) {
        guard let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                as? NSPersistentCloudKitContainer.Event else { return }
        let operation = CloudSyncStatus.Operation(event.type)
        let id = event.identifier
        let end = event.endDate
        let failure = event.succeeded ? nil : event.error?.localizedDescription ?? "Hãy kiểm tra kết nối iCloud."
        Task { @MainActor in
            cloud.update(operation, id: id, end: end, failure: failure)
            if operation == .download, end != nil, failure == nil {
                await library.refreshAfterImport()
            }
        }
    }
}
