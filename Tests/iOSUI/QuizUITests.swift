import XCTest

final class QuizUITests: XCTestCase {
    @MainActor func testOpenQuizAndChangeDirection() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-syncLibraryWithCloudKit", "NO"]
        app.launch()
        app.tabBars.buttons["Ôn tập"].tap()
        let open = app.buttons["Trắc nghiệm"]
        XCTAssertTrue(open.waitForExistence(timeout: 8))
        open.tap()
        let reverse = app.segmentedControls.buttons["Việt → Anh"]
        XCTAssertTrue(reverse.waitForExistence(timeout: 5))
        reverse.tap()
        XCTAssertTrue(reverse.isSelected)
        app.buttons["Đóng"].tap()
        XCTAssertTrue(app.navigationBars["Ôn tập"].waitForExistence(timeout: 5))
    }
}

extension QuizUITests {
    @MainActor func testOpenNotebookAndFilterResolvedWords() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-syncLibraryWithCloudKit", "NO"]
        app.launch()
        let notebook = app.buttons["Sổ tay lỗi sai"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 10))
        notebook.tap()
        let resolved = app.segmentedControls.buttons["Đã khắc phục"]
        XCTAssertTrue(resolved.waitForExistence(timeout: 5))
        resolved.tap()
        XCTAssertTrue(resolved.isSelected)
        app.buttons["Đóng"].tap()
    }
}
