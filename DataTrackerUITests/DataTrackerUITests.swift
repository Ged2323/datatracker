import XCTest

@MainActor
final class DataTrackerUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestScreenshots"]
        setupSnapshot(app)
        app.launch()

        sleep(3)

        snapshot("01_HomeScreen")

        app.swipeUp()
        sleep(1)

        snapshot("02_UsageChart")

        app.swipeUp()
        sleep(1)

        snapshot("03_DailyBudget")
    }
}
