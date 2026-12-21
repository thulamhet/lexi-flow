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
