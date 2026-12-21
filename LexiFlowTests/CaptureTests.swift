import Testing
@testable import LexiFlow
@Test func appLoads() { #expect(String(describing: LexiFlowApp.self) == "LexiFlowApp") }
