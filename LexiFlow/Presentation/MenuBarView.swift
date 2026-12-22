import SwiftUI

struct MenuBarView: View {
    @Bindable var model: AppCoordinator

    var body: some View {
        Button { model.openLibrary(.overview) } label: {
            Label("Mở LexiFlow", systemImage: "house")
        }.keyboardShortcut("o")
        Button { model.openLibrary() } label: {
            Label("Thư viện từ vựng", systemImage: "books.vertical")
        }.keyboardShortcut("l")
        Divider()
        Text(model.trusted ? "Accessibility granted" : "Accessibility required").onAppear { model.refresh() }
        if !model.trusted {
            Text("Allow LexiFlow to read selected words locally.")
            Button("Enable Accessibility…") { model.request() }
        }
        Button("Check Permission") { model.refresh() }
        Toggle("Double-click & ⌥ Drag", isOn: $model.enabled)
        Text("Hold ⌥ when releasing a selection to look up a phrase.")
        LookupOptions(model: model)
        Toggle("Clipboard Fallback (Session Only)", isOn: $model.fallback)
        Text("Simulates Copy. Clipboard restoration is best effort.")
        Divider()
        Button("Quit LexiFlow") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}

struct LookupOptions: View {
    @Bindable var model: AppCoordinator

    var body: some View {
        Toggle("Chỉ tra từ điển · Không dùng AI", isOn: Binding(
            get: { model.lookup.offlineOnly },
            set: { model.receive(nil); model.lookup.offlineOnly = $0 }))
        Button("Nguồn từ điển Thích Học…") {
            model.showDictionaryCredits()
        }
        Menu("AI · \(model.lookup.useApple ? model.lookup.appleName : model.lookup.model)") {
            Button {
                model.receive(nil)
                model.lookup.useApple = true
            } label: {
                Label(model.lookup.appleName, systemImage: model.lookup.useApple ? "checkmark" : "apple.logo")
            }.disabled(model.lookup.appleStatus != nil)
            if let reason = model.lookup.appleStatus { Text(reason) }
            Divider()
            Text(model.lookup.status)
            Button("Làm mới danh sách mô hình") { Task { await model.lookup.refresh() } }
            ForEach(model.lookup.available, id: \.self) { name in
                Button(name) {
                    model.receive(nil)
                    model.lookup.useApple = false
                    model.lookup.model = name
                }
            }
        }.disabled(model.lookup.offlineOnly).task { if !model.lookup.offlineOnly { await model.lookup.refresh() } }
        Menu("Ứng dụng loại trừ") {
            ForEach(model.applications, id: \.self) { bundle in
                Toggle(bundle, isOn: Binding(
                    get: { model.excluded.contains(bundle) },
                    set: { excluded in
                        if excluded { model.excluded.insert(bundle) }
                        else { model.excluded.remove(bundle) }
                    }))
            }
        }
    }
}
