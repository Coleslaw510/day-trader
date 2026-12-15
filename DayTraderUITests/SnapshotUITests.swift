import XCTest

/// Drives the real app on a simulator, places a simulated trade, and attaches
/// screenshots of every screen so the UI can be reviewed without a device.
final class SnapshotUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testCaptureAllScreens() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ResetAccountState"]
        app.launch()

        // Portfolio dashboard
        let valueLabel = app.staticTexts
            .matching(NSPredicate(format: "label CONTAINS[c] %@", "portfolio value"))
            .firstMatch
        XCTAssertTrue(valueLabel.waitForExistence(timeout: 20), "Portfolio header did not appear")
        waitForQuotes(app)
        capture(app, name: "01-portfolio")

        // Markets
        let marketsTab = app.tabBars.buttons["Markets"]
        XCTAssertTrue(marketsTab.waitForExistence(timeout: 10))
        marketsTab.tap()
        waitForQuotes(app)
        capture(app, name: "02-markets")

        // Symbol detail
        let symbolCell = app.staticTexts["AAPL"].firstMatch
        if symbolCell.waitForExistence(timeout: 10) {
            symbolCell.tap()
            sleep(8)
            capture(app, name: "03-symbol-detail")
        } else {
            XCTFail("Watchlist row for AAPL was not found")
            return
        }

        // Trade ticket
        let buyButton = app.buttons["Buy"].firstMatch
        if buyButton.waitForExistence(timeout: 10) {
            buyButton.tap()
            sleep(2)
            let field = app.textFields.firstMatch
            if field.waitForExistence(timeout: 5) {
                field.tap()
                field.typeText("2")
            }
            sleep(1)
            capture(app, name: "04-trade-ticket")

            // Submit the trade
            let submit = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Buy '")).firstMatch
            if submit.waitForExistence(timeout: 5) {
                submit.tap()
                sleep(3)
            }
        }

        // Portfolio with a position
        app.tabBars.buttons["Portfolio"].firstMatch.tap()
        sleep(3)
        capture(app, name: "05-portfolio-with-position")

        // Activity
        app.tabBars.buttons["Activity"].firstMatch.tap()
        sleep(3)
        capture(app, name: "06-activity")

        // Learn
        app.tabBars.buttons["Learn"].firstMatch.tap()
        sleep(2)
        capture(app, name: "07-learn")

        // Sanity checks on the ledger
        app.tabBars.buttons["Portfolio"].firstMatch.tap()
        sleep(2)
        let holdings = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "holdings")).firstMatch
        let empty = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "no positions yet")).firstMatch
        XCTAssertTrue(holdings.exists || empty.exists)
    }

    // MARK: Helpers

    private func waitForQuotes(_ app: XCUIApplication) {
        // Give the refresh loop time to pull live quotes.
        let deadline = Date().addingTimeInterval(20)
        while Date() < deadline {
            if app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '$'")).count > 2 {
                break
            }
            sleep(1)
        }
        sleep(2)
    }

    private func capture(_ app: XCUIApplication, name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
