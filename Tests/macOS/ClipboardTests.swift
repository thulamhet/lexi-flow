import AppKit
import Testing
@testable import LexiFlow

@MainActor @Test func restoreUnlessReplaced() throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    board.clearContents()
    board.setString("original", forType: .string)
    board.setString("<b>original</b>", forType: .html)
    let snapshot = try #require(ClipboardSnapshot(board))
    board.clearContents()
    board.setString("selection", forType: .string)
    let copy = board.changeCount
    #expect(snapshot.restore(board, after: copy))
    #expect(board.string(forType: .html) == "<b>original</b>")
    board.clearContents()
    board.setString("new", forType: .string)
    #expect(!snapshot.restore(board, after: copy))
    #expect(board.string(forType: .string) == "new")
}
