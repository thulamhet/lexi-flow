import SwiftUI

struct MenuBarView: View {
    @Bindable var model: AppCoordinator

    var body: some View {
        Toggle("Automatic Double-click", isOn: $model.enabled)
        Divider()
        Button("Quit LexiFlow") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}
