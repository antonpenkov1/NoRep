import XCTest

/// Rotation on a real phone comes from tilting it, not from code.
/// XCUIDevice.orientation simulates exactly that tilt.
final class OrientationUITests: XCTestCase {
    private func launchWorkout() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-DemoRoute", "workout-emom"]
        app.launch()
        // The simulator keeps its last orientation between runs.
        XCUIDevice.shared.orientation = .portrait
        // A run that ended sideways can leave the screen in landscape.
        let portrait = app.buttons["Portrait"]
        if !app.buttons["Landscape"].waitForExistence(timeout: 10) {
            if portrait.exists {
                portrait.tap()
            } else if app.buttons["EMOM 10"].exists {
                // The demo route sometimes leaves the app on Home: start from there.
                app.buttons["EMOM 10"].tap()
            }
        }
        XCTAssertTrue(app.buttons["Landscape"].waitForExistence(timeout: 10), "workout screen did not open")
        return app
    }

    private func isLandscape(_ app: XCUIApplication) -> Bool {
        let frame = app.windows.firstMatch.frame
        return frame.width > frame.height
    }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testTiltRotatesWorkout() {
        let app = launchWorkout()
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        snap("tilt-landscape")
        XCTAssertTrue(isLandscape(app), "tilting did not rotate the workout screen")
        XCUIDevice.shared.orientation = .portrait
    }

    func testButtonRotatesWorkout() {
        let app = launchWorkout()
        app.buttons["Landscape"].tap()
        sleep(2)
        snap("button-landscape")
        XCTAssertTrue(isLandscape(app), "landscape button did not rotate")
        app.buttons["Portrait"].tap()
        sleep(2)
        XCTAssertFalse(isLandscape(app), "portrait button did not rotate back")
    }

    /// Taps on the digits, the header and the edges all toggle pause in landscape.
    func testTapAnywherePausesInLandscape() {
        let app = launchWorkout()
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        XCTAssertTrue(isLandscape(app))
        let paused = app.staticTexts["PAUSED"]
        let window = app.windows.firstMatch
        let spots: [(String, CGVector)] = [
            ("digits", CGVector(dx: 0.5, dy: 0.5)),
            ("header", CGVector(dx: 0.5, dy: 0.06)),
            // The middle of the very edges belongs to the Dynamic Island cutout.
            ("left edge", CGVector(dx: 0.05, dy: 0.3)),
            ("right edge", CGVector(dx: 0.95, dy: 0.45)),
            ("bottom middle", CGVector(dx: 0.5, dy: 0.95)),
            ("left of digits", CGVector(dx: 0.1, dy: 0.5)),
        ]
        for (index, spot) in spots.enumerated() {
            window.coordinate(withNormalizedOffset: spot.1).tap()
            sleep(1)
            let shouldBePaused = index % 2 == 0
            XCTAssertEqual(paused.exists, shouldBePaused, "tap on \(spot.0) did not toggle pause")
        }
        snap("landscape-after-taps")
        XCUIDevice.shared.orientation = .portrait
    }
}
