import XCTest

final class MirrorWardrobeUITests: XCTestCase {
    @MainActor func testWardrobe() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["Oxford shirt"].waitForExistence(timeout: 8))
        app.buttons["choose-Denim"].tap()
        XCTAssertTrue(app.staticTexts["Denim jacket"].exists)
        app.buttons["About Mirror"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 4))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["action"].isEnabled)
    }
}
