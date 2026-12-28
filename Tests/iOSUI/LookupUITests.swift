import XCTest

final class LookupUITests: XCTestCase {
    @MainActor func testOfflineLookup() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-syncLibraryWithCloudKit", "NO"]
        app.launch()
        let open = app.buttons["Tra từ hoặc cụm từ tiếng Anh"]
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        open.tap()
        let field = app.textFields["Từ hoặc cụm từ tiếng Anh"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("jellyfish\n")
        let result = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "sứa")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Lưu tất cả nghĩa"].exists)
    }
}
