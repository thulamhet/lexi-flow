import XCTest

final class ReviewUITests: XCTestCase {
    @MainActor func testReminderSettingsAndWidgetLink() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-syncLibraryWithCloudKit", "NO"]
        app.launch()
        app.tabBars.buttons["Cài đặt"].tap()
        XCTAssertTrue(app.switches["Nhắc mỗi ngày"].waitForExistence(timeout: 5))
        app.open(try XCTUnwrap(URL(string: "lexiflow://review")))
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if springboard.alerts.firstMatch.waitForExistence(timeout: 2) {
            springboard.alerts.firstMatch.buttons["Open"].tap()
        }
        XCTAssertTrue(app.navigationBars["Ôn tập"].waitForExistence(timeout: 8))
    }
}

extension ReviewUITests {
    @MainActor func testLibraryFiltersAndWeeklyMetrics() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-syncLibraryWithCloudKit", "NO"]
        app.launch()
        app.tabBars.buttons["Thư viện"].tap()
        let favorites = app.segmentedControls.buttons["Yêu thích"]
        XCTAssertTrue(favorites.waitForExistence(timeout: 8))
        favorites.tap()
        XCTAssertTrue(favorites.isSelected)
        app.tabBars.buttons["Thống kê"].tap()
        let words = app.segmentedControls.buttons["Từ mới"]
        XCTAssertTrue(words.waitForExistence(timeout: 8))
        words.tap()
        XCTAssertTrue(words.isSelected)
        let reviews = app.segmentedControls.buttons["Lượt ôn"]
        reviews.tap()
        XCTAssertTrue(reviews.isSelected)
    }
}
