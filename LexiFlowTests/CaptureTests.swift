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
