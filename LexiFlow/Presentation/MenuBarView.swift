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
        Menu("Excluded Applications") {
            ForEach(model.applications, id: \.self) { bundle in
                Toggle(bundle, isOn: Binding(
                    get: { model.excluded.contains(bundle) },
                    set: { excluded in
                        if excluded { model.excluded.insert(bundle) }
                        else { model.excluded.remove(bundle) }
                    }))
            }
        }
        Toggle("Clipboard Fallback (Session Only)", isOn: $model.fallback)
        Text("Simulates Copy. Clipboard restoration is best effort.")
        Divider()
        Button("Quit LexiFlow") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}
