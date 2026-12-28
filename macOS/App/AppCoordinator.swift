import SwiftUI

@Observable @MainActor final class AppCoordinator {
    var trusted = AccessibilityPermission.granted
    func refresh() { trusted = AccessibilityPermission.granted }
    func request() { AccessibilityPermission.request() }
    var enabled = UserDefaults.standard.object(forKey: "automatic") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled, forKey: "automatic"); updateMonitor() }
    }

    private let capture: CaptureSelectedText
    private let monitor = GlobalMouseMonitor()
    private var pending: Task<Void, Never>?
    private var active: UUID?
    private let clipboard = ClipboardTextCapture()
    var fallback = false
    var excluded = Set(UserDefaults.standard.stringArray(forKey: "excluded") ?? []) {
        didSet {
            UserDefaults.standard.set(Array(excluded), forKey: "excluded")
            receive(nil)
        }
    }
    var applications: [String] { GlobalMouseMonitor.allowed }
    private let panel: LookupPanelController
    let cloud = CloudSyncStatus()
    let library: LibraryViewModel

    let lookup: LookupViewModel

    init(capture: CaptureSelectedText, lookup: LookupViewModel, library: LibraryViewModel) {
        self.library = library
        panel = LookupPanelController(library: library)
        self.lookup = lookup
        self.capture = capture
        panel.openSense = { [weak self] id in self?.openLibrary(sense: id) }
        diagnose("Accessibility granted: \(trusted)")
        if NSClassFromString("XCTestCase") == nil { updateMonitor() }
    }

    private var libraryWindow: NSWindow?

    private var dictionaryCredits: (url: URL, summary: String)? {
        guard let url = Bundle.main.url(forResource: "DictionaryCredits", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return (url, text.components(separatedBy: "\n\n").first ?? text)
    }

    func showDictionaryCredits() {
        guard let credits = dictionaryCredits else { return }
        receive(nil)
        let alert = NSAlert()
        alert.messageText = "Từ điển Anh–Việt Thích Học"
        alert.informativeText = credits.summary
        alert.addButton(withTitle: "Đóng")
        alert.addButton(withTitle: "Xem toàn bộ giấy phép")
        NSApp.activate()
        if alert.runModal() == .alertSecondButtonReturn { NSWorkspace.shared.open(credits.url) }
    }

    var page = WorkspacePage.overview

    var selectedSense: UUID?
    var topicFilter: String?
    private(set) var librarySession = UUID()

    func openLibrary(_ destination: WorkspacePage = .library, sense: UUID? = nil) {
        if let sense {
            selectedSense = sense
            topicFilter = nil
            librarySession = UUID()
        }
        page = destination
        receive(nil)
        if libraryWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: WorkspaceView(app: self)))
            window.title = "LexiFlow"
            window.styleMask = [.titled, .closable, .resizable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 1040, height: 680))
            window.center()
            libraryWindow = window
        }
        Task { await library.refresh() }
        NSApp.activate()
        libraryWindow?.makeKeyAndOrderFront(nil)
    }

    private func diagnose(_ message: String) {
        #if DEBUG
        if CommandLine.arguments.contains("--diagnose") {
            FileHandle.standardError.write(Data((message + "\n").utf8))
        }
        #endif
    }

    private func updateMonitor() {
        if enabled {
            monitor.start { [weak self] in self?.receive($0) }
        } else {
            monitor.stop()
            receive(nil)
        }
    }

    private func current(_ id: UUID, _ target: Target) -> Bool {
        active == id && !Task.isCancelled && enabled && AccessibilityPermission.granted &&
        NSWorkspace.shared.frontmostApplication?.processIdentifier == target.pid
    }

    private func display(_ item: CapturedText, target: Target, id: UUID) async {
        let close = { [weak self] in
            guard let self, self.active == id else { return }
            self.receive(nil)
        }
        if item.text.lowercased() == "thichhoc", let credits = dictionaryCredits {
            panel.show(item, at: target.point, state: .credits(credits.summary)) { close() }
            return
        }
        let entries = try? await lookup.dictionary.entries(for: item.text)
        guard current(id, target) else { return }
        if let entries, !entries.isEmpty {
            let result = DictionaryResult(entries: entries, offline: lookup.offlineOnly)
            panel.show(item, at: target.point, state: .dictionary(result)) { close() }
            guard !lookup.offlineOnly else { return }
            let state = await lookup.resolve(item, entries: entries) { [weak self] meaning in
                await self?.previewDictionary(meaning, result: result, id: id, target: target)
            }
            if current(id, target) { result.accept(state) }
            else if active == id { panel.hide() }
            return
        }
        if lookup.offlineOnly {
            let message = entries == nil ? "Không mở được từ điển." : "Không tìm thấy trong Thích Học. Có thể bật AI trong menu LexiFlow."
            panel.show(item, at: target.point, state: .failed(message)) { close() }
            return
        }
        panel.show(item, at: target.point, state: .loading) { close() }
        let result = await lookup.resolve(item) { [weak self] meaning in
            await self?.showPreview(meaning, item: item, target: target, id: id)
        }
        guard current(id, target) else {
            if active == id { panel.hide() }
            return
        }
        panel.show(item, at: target.point, state: result) { close() }
    }

    private func previewDictionary(_ meaning: String, result: DictionaryResult, id: UUID, target: Target) {
        guard current(id, target), result.entries.count > 1 || result.entries.first?.meanings.count != 1 else { return }
        result.preview = meaning
    }

    private func showPreview(_ meaning: String, item: CapturedText, target: Target, id: UUID) {
        guard current(id, target) else { return }
        panel.show(item, at: target.point, state: .meaning(meaning)) { [weak self] in self?.receive(nil) }
    }

    func receive(_ target: Target?) {
        pending?.cancel()
        if target != nil { diagnose("Lookup gesture received") }
        active = nil
        panel.hide()
        guard let target, !excluded.contains(target.bundle), enabled, AccessibilityPermission.granted else { return }
        let id = UUID()
        active = id
        pending = Task { [self] in
            for attempt in 0...2 {
                try? await Task.sleep(for: .milliseconds(60))
                guard current(id, target) else { return }
                let result = await capture.read(target) { self.current(id, target) }
                guard current(id, target) else { return }
                switch result {
                case .found: diagnose("Selection received")
                case .blocked: diagnose("Selection blocked")
                default: diagnose("Selection unavailable")
                }
                switch result {
                case .blocked, .warmingUp: return
                case .unsupported:
                    guard attempt == 2, fallback, !target.isDrag else { continue }
                    let copied = await clipboard.read(target: target) { self.current(id, target) && self.fallback }
                    guard let copied, current(id, target), fallback else { return }
                    let item = CapturedText(text: copied, source: target.bundle, method: .clipboard)
                    await display(item, target: target, id: id)
                case .found(let text, let sentence):
                    let selection = CapturedText(text: text, source: target.bundle, method: .accessibility, sentence: sentence)
                    await display(selection, target: target, id: id)
                    return
                }
            }
        }
    }
}
