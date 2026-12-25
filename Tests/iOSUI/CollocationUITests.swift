import XCTest

final class CollocationUITests: XCTestCase {
    @MainActor func testPracticeBothModes() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-syncLibraryWithCloudKit", "NO"]
        app.launch()
        app.tabBars.buttons["Ôn tập"].tap()
        app.buttons["Cụm từ"].tap()
        XCTAssertTrue(app.staticTexts["make progress"].waitForExistence(timeout: 6))
        app.buttons["Chọn động từ"].tap()
        XCTAssertTrue(app.staticTexts["Câu 1/10"].waitForExistence(timeout: 5))
        app.buttons["Danh sách"].tap()
        app.buttons["Điền cả cụm"].tap()
        let input = app.textFields["Nhập cả cụm từ"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("not the answer\n")
        XCTAssertTrue(app.buttons["Câu tiếp theo"].waitForExistence(timeout: 5))
        app.buttons["Câu tiếp theo"].tap()
        XCTAssertTrue(app.staticTexts["Câu 2/10"].waitForExistence(timeout: 5))
    }
}
