import SwiftUI

@main struct LexiFlowApp: App {
    @State private var coordinator = AppContainer.makeCoordinator()

    var body: some Scene {
        MenuBarExtra("LexiFlow", systemImage: "book.closed") {
            MenuBarView(model: coordinator)
        }
    }
}

@MainActor enum AppContainer {
    static func makeCoordinator() -> AppCoordinator {
        AppCoordinator(capture: CaptureSelectedText(service: AccessibilityTextCapture(primaryHeight: CGDisplayBounds(CGMainDisplayID()).height)))
    }
}
