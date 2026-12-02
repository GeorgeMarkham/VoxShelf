import XCTest

final class AudiobookFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestingStubMode"]
        app.launch()
        return app
    }

    private func openFirstResult(_ app: XCUIApplication) {
        app.tabBars.buttons["Search"].tap()
        let field = app.textFields["search_text_field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Dickens")
        app.buttons["search_submit_button"].tap()
        let row = app.buttons["book_row_1"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
    }

    func testSearchAndPlayFlow() throws {
        let app = launch()
        openFirstResult(app)
        let chapter = app.buttons["chapter_row_0"]
        XCTAssertTrue(chapter.waitForExistence(timeout: 5))
        chapter.tap()
        XCTAssertTrue(app.otherElements["mini_player_bar"].waitForExistence(timeout: 5))
    }

    func testDownloadAudiobookForOfflineListening() throws {
        let app = launch()
        openFirstResult(app)
        let download = app.buttons["download_book_button"]
        XCTAssertTrue(download.waitForExistence(timeout: 5))
        download.tap()
        XCTAssertTrue(app.buttons["remove_download_button"].waitForExistence(timeout: 10))
    }
}
