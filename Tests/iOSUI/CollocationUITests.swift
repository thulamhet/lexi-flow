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

    @MainActor func testPracticeFilteredPhraseAndRetry() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-syncLibraryWithCloudKit", "NO"]
        app.launch()
        app.tabBars.buttons["Ôn tập"].tap()
        app.buttons["Cụm từ"].tap()
        let search = app.textFields["Tìm cụm từ hoặc nghĩa"]
        XCTAssertTrue(search.waitForExistence(timeout: 6))
        search.tap()
        search.typeText("make progress\n")
        XCTAssertTrue(app.staticTexts["1 cụm từ"].waitForExistence(timeout: 4))
        app.buttons["Chọn động từ"].tap()
        XCTAssertTrue(app.staticTexts["Câu 1/1"].waitForExistence(timeout: 4))
        app.buttons["do"].tap()
        XCTAssertTrue(app.staticTexts["Bạn chọn “do”"].waitForExistence(timeout: 4))
        app.buttons["Xem kết quả"].tap()
        XCTAssertTrue(app.staticTexts["0/1"].waitForExistence(timeout: 4))
        app.buttons["Luyện lại câu sai"].tap()
        app.buttons["make"].tap()
        app.buttons["Xem kết quả"].tap()
        XCTAssertTrue(app.staticTexts["Đúng tất cả!"].waitForExistence(timeout: 4))
    }
}
