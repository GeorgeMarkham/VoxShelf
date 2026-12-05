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
        let field = app.searchFields.firstMatch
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

    func testLengthFilterHidesNonMatchingAndResetRestores() throws {
        let app = searchForDickens()
        openFilterMenu(app)
        let under3 = app.buttons["Under 3 hours"]
        XCTAssertTrue(under3.waitForExistence(timeout: 5))
        under3.tap()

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
        let english = app.buttons["English"]
        XCTAssertTrue(english.waitForExistence(timeout: 5))
        english.tap()
        XCTAssertTrue(app.buttons["book_row_1"].waitForExistence(timeout: 5))
    }

    func testMatchingLengthKeepsResult() throws {
        let app = searchForDickens()
        openFilterMenu(app)
        let over10 = app.buttons["Over 10 hours"]
        XCTAssertTrue(over10.waitForExistence(timeout: 5))
        over10.tap()
        XCTAssertTrue(app.buttons["book_row_1"].waitForExistence(timeout: 5))
    }
}
