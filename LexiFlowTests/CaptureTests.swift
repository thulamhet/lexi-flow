import Testing
@testable import LexiFlow

@Test func validateSelection() {
    #expect(CaptureSelectedText.validate("  well-being  ") == "well-being")
    #expect(CaptureSelectedText.validate("take part in") == "take part in")
    for input in [" ", "123", "a@b.com", "https://example.org", String(repeating: "x", count: 151)] {
        #expect(CaptureSelectedText.validate(input) == nil)
    }
}

private struct Delayed: TextCaptureService {
    func read(_ target: Target) async -> Selection {
        try? await Task.sleep(for: .milliseconds(50))
        return .found("stale")
    }
}

@Test func cancelledCaptureCannotPublish() async {
    let task = Task {
        await CaptureSelectedText(service: Delayed()).read(Target(pid: 1, bundle: "test", point: .zero))
    }
    task.cancel()
    guard case .blocked = await task.value else { Issue.record("Published cancelled result"); return }
}

import Foundation
@Test func secondaryDisplayEdges() {
    let frame = CGRect(x: -1440, y: 300, width: 1440, height: 900)
    let size = CGSize(width: 340, height: 160)
    for point in [CGPoint(x: -1, y: 301), CGPoint(x: -1440, y: 1199)] {
        let origin = PanelPositioner.origin(at: point, size: size, frame: frame)
        #expect(frame.contains(CGRect(origin: origin, size: size)))
    }
}

@Test func sentenceIsolation() {
    #expect(SentenceContext.extract("bank", from: "We left. The bank closed. Go home.") == "The bank closed.")
    #expect(SentenceContext.extract("bank", from: "A bank by the river bank.") == nil)
}

@Test func disambiguateRepeatedWordsByUTF16Offset() {
    let text = "🏦 The bank closed. We sat on the river bank."
    let range = (text as NSString).range(of: "bank", options: .backwards)
    #expect(SentenceContext.extract("bank", from: text, selection: range) == "We sat on the river bank.")
    #expect(SentenceContext.extract("bank", from: text, selection: NSRange(location: 1, length: 4)) == nil)
}

@MainActor @Test func phraseGestureRequiresIntentAndSameProcess() {
    let start = Target(pid: 1, bundle: "app", point: .zero)
    let end = Target(pid: 1, bundle: "app", point: CGPoint(x: 100, y: 2))
    let other = Target(pid: 2, bundle: "app", point: end.point)
    #expect(GlobalMouseMonitor.selectionStart(from: start, to: end, option: true)?.isDrag == true)
    #expect(GlobalMouseMonitor.selectionStart(from: start, to: end, option: false) == nil)
    #expect(GlobalMouseMonitor.selectionStart(from: start, to: start, option: true) == nil)
    #expect(GlobalMouseMonitor.selectionStart(from: start, to: other, option: true) == nil)
}

@Test func zeroCharacterCountAtDocumentEnd() {
    let passage = String(repeating: "Earlier. ", count: 120) + "The bank closed. We sat by the bank."
    let range = (passage as NSString).range(of: "bank", options: .backwards)
    var calls = 0
    let sentence = SelectionWindow.sentence(for: "bank", range: range, count: 0) { window in
        calls += 1
        #expect(window.length <= 1004)
        guard NSMaxRange(window) <= passage.utf16.count else { return nil }
        return (passage as NSString).substring(with: window)
    }
    #expect(sentence == "We sat by the bank.")
    #expect(calls <= 10)
}

@Test func verifySelectionBeforeUsingSurroundingText() {
    let passage = "Please take into account the cost."
    let range = (passage as NSString).range(of: "take into account ")
    #expect(SelectionWindow.sentence(for: "take into account ", range: range, count: nil) { _ in passage } == passage)
    #expect(SelectionWindow.sentence(for: "bank", range: NSRange(location: 0, length: 4), count: 0) { _ in "The bank closed." } == nil)
    #expect(SentenceContext.extract("bank", from: "Email bank@example.com now.") == nil)
}

private actor BrowserSelection: TextCaptureService {
    private(set) var attempts = 0
    let initial: Selection

    init(_ initial: Selection) { self.initial = initial }

    func read(_ target: Target) async -> Selection {
        attempts += 1
        return attempts == 1 ? initial : .found("bank")
    }
}

@Test func retryBrowserWarmupButNeverBlockedFields() async {
    let target = Target(pid: 1, bundle: "com.microsoft.edgemac", point: .zero)
    let browser = BrowserSelection(.warmingUp)
    let result = await CaptureSelectedText(service: browser).read(target)
    guard case .found("bank", _) = result else { Issue.record("Missed browser selection"); return }
    #expect(await browser.attempts == 2)
    let protected = BrowserSelection(.blocked)
    let denied = await CaptureSelectedText(service: protected).read(target)
    guard case .blocked = denied else { Issue.record("Retried a blocked field"); return }
    #expect(await protected.attempts == 1)
}

@MainActor @Test func stopBrowserWarmupAfterFocusChanges() async {
    let browser = BrowserSelection(.warmingUp)
    let target = Target(pid: 1, bundle: "com.microsoft.edgemac", point: .zero)
    let result = await CaptureSelectedText(service: browser).read(target) { false }
    guard case .blocked = result else { Issue.record("Read after switching apps"); return }
    #expect(await browser.attempts == 1)
}
