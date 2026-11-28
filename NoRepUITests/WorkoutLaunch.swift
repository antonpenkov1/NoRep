import XCTest

extension XCTestCase {
    func launchWorkout() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-DemoRoute", "workout-emom", "-MuteSounds", "1"]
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
}
