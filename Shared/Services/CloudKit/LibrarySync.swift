import Foundation
import Security

enum LibrarySync {
    static let identifier = "iCloud.com.nguyencongthu.lexiflow"
    static let preference = "syncLibraryWithCloudKit"
    static let available: Bool = {
        #if os(iOS)
        return true
        #else
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        func values(_ key: String) -> [String] {
            SecTaskCopyValueForEntitlement(task, key as CFString, nil) as? [String] ?? []
        }
        return values("com.apple.developer.icloud-container-identifiers").contains(identifier)
            && values("com.apple.developer.icloud-services").contains("CloudKit")
        #endif
    }()
    static let enabled = available && UserDefaults.standard.bool(forKey: preference)
}
