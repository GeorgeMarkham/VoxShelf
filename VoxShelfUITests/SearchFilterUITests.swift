import XCTest

final class SearchFilterUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func searchForDickens() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestingStubMode"]
        app.launch()
        app.tabBars.buttons["Search"].tap()
        let field = app.textFields["Title or author"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Dickens")
        XCTAssertTrue(app.buttons["book_row_1"].waitForExistence(timeout: 5))
        return app
    }

    private func openFilterMenu(_ app: XCUIApplication) {
        let filter = app.buttons["Filter"]
        XCTAssertTrue(filter.waitForExistence(timeout: 5))
        filter.tap()
    }

    private func menuItem(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: name).firstMatch
    }

    func testNonMatchingLanguageHidesResultAndResetRestores() throws {
        let app = searchForDickens()
        openFilterMenu(app)
        let french = menuItem(app, "French")
        XCTAssertTrue(french.waitForExistence(timeout: 5))
        french.tap()

        XCTAssertTrue(app.staticTexts["No results match your filters."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["book_row_1"].exists)

        let reset = app.buttons["Reset Filters"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        reset.tap()
        XCTAssertTrue(app.buttons["book_row_1"].waitForExistence(timeout: 5))
    }

    func testMatchingLanguageKeepsResult() throws {
        let app = searchForDickens()
        openFilterMenu(app)
        let english = menuItem(app, "English")
        XCTAssertTrue(english.waitForExistence(timeout: 5))
        english.tap()
        XCTAssertTrue(app.buttons["book_row_1"].waitForExistence(timeout: 5))
    }
}
