import XCTest

/// Finish needs a 3-second hold: a stray tap in the gym must not end the workout.
final class FinishUITests: XCTestCase {
    private func assertStillRunning(_ app: XCUIApplication, _ message: String) {
        XCTAssertTrue(app.buttons["Landscape"].exists || app.buttons["Portrait"].exists, message)
        XCTAssertFalse(app.staticTexts["PAUSED"].exists, "\(message): workout got paused")
    }

    func testTapAndShortHoldDoNotFinish() {
        let app = launchWorkout()
        let finish = app.buttons["finish-hold"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        finish.tap()
        sleep(1)
        assertStillRunning(app, "a tap finished the workout")
        finish.press(forDuration: 1)
        sleep(1)
        assertStillRunning(app, "a 1-second hold finished the workout")
    }

    func testThreeSecondHoldFinishes() {
        let app = launchWorkout()
        let finish = app.buttons["finish-hold"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        finish.press(forDuration: 3.5)
        XCTAssertTrue(app.buttons["DONE"].waitForExistence(timeout: 5), "3-second hold did not finish")
    }

    func testLandscapeHoldFinishes() {
        let app = launchWorkout()
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        let finish = app.buttons["finish-hold"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        finish.tap()
        sleep(1)
        assertStillRunning(app, "a tap finished the workout in landscape")
        finish.press(forDuration: 3.5)
        XCTAssertTrue(app.buttons["DONE"].waitForExistence(timeout: 5), "3-second hold did not finish in landscape")
        XCUIDevice.shared.orientation = .portrait
    }
}
