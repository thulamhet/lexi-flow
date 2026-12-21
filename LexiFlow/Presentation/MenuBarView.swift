import SwiftUI

struct MenuBarView: View {
    @Bindable var model: AppCoordinator

    var body: some View {
        Text(model.trusted ? "Accessibility granted" : "Accessibility required").onAppear { model.refresh() }
        if !model.trusted {
            Text("Allow LexiFlow to read selected words locally.")
            Button("Enable Accessibility…") { model.request() }
        }
        Button("Check Permission") { model.refresh() }
        Toggle("Automatic Double-click", isOn: $model.enabled)
        Divider()
        Button("Quit LexiFlow") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}
