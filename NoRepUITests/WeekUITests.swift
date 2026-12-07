import XCTest

/// Training log: set editor (wheels, − / +, presets, keyboard), ghost values,
/// picking exercises, kg/lb switch. Screenshots go to the result bundle.
final class WeekUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func launchWeek() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-DemoRoute", "week", "-MuteSounds", "1"]
        app.launch()
        if !app.staticTexts["Back Squat"].waitForExistence(timeout: 5) {
            app.tabBars.buttons["Week"].tap()
        }
        XCTAssertTrue(app.staticTexts["Back Squat"].waitForExistence(timeout: 10), "week screen did not open")
        return app
    }

    private func snap(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func label(_ app: XCUIApplication, _ id: String) -> String {
        app.staticTexts[id].label
    }

    /// Today's Back Squat summary as shown on the Progress tab.
    private func assertProgressShows(_ app: XCUIApplication, _ text: String, file: StaticString = #filePath, line: UInt = #line) {
        app.tabBars.buttons["Progress"].tap()
        let match = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 5), "Progress does not show \(text)", file: file, line: line)
    }

    func testCheckingEmptySetAcceptsLastTime() {
        let app = launchWeek()
        snap(app, "week-top")
        XCTAssertEqual(app.buttons["set-3"].label, "Set 3, empty")
        app.buttons["done-3"].tap()
        XCTAssertEqual(app.buttons["done-3"].label, "Set done")
        XCTAssertEqual(app.buttons["set-3"].label, "Set 3: 82.5 kg × 5")
        assertProgressShows(app, "2×5 @ 85, 1×5 @ 82.5")
    }

    func testEditorWheelsButtonsAndPresets() {
        let app = launchWeek()
        app.buttons["set-3"].tap()
        // Opens on last time's numbers.
        XCTAssertTrue(app.staticTexts["weight-value"].waitForExistence(timeout: 5))
        XCTAssertEqual(label(app, "weight-value"), "82.5")
        XCTAssertEqual(label(app, "reps-value"), "5")
        snap(app, "editor")

        app.buttons["weight-plus"].tap()
        XCTAssertEqual(label(app, "weight-value"), "85")
        app.buttons["preset-plus-5"].tap()
        XCTAssertEqual(label(app, "weight-value"), "90")
        app.buttons["reps-minus"].tap()
        XCTAssertEqual(label(app, "reps-value"), "4")

        app.pickerWheels.element(boundBy: 0).adjust(toPickerWheelValue: "100")
        XCTAssertEqual(label(app, "weight-value"), "100")
        app.buttons["preset-above"].tap()
        XCTAssertEqual(label(app, "weight-value"), "85")
        XCTAssertEqual(label(app, "reps-value"), "5")
        app.pickerWheels.element(boundBy: 1).adjust(toPickerWheelValue: "3")
        app.pickerWheels.element(boundBy: 0).adjust(toPickerWheelValue: "100")

        app.buttons["editor-done"].tap()
        XCTAssertEqual(app.buttons["set-3"].label, "Set 3: 100 kg × 3")
        XCTAssertEqual(app.buttons["done-3"].label, "Set done")
        assertProgressShows(app, "2×5 @ 85, 1×3 @ 100")
    }

    func testEditorKeyboardKeepsDecimal() {
        let app = launchWeek()
        app.swipeUp()
        app.buttons["set-4"].tap()
        app.buttons["editor-mode"].tap()
        let weight = app.textFields["type-weight"]
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        weight.tap()
        weight.clearAndType("90.5")
        let reps = app.textFields["type-reps"]
        reps.tap()
        reps.clearAndType("3")
        snap(app, "editor-keyboard")
        app.buttons["editor-save"].tap()
        XCTAssertEqual(app.buttons["set-4"].label, "Set 4: 90.5 kg × 3")
        // Saved without ✓: the set is entered but not marked done.
        XCTAssertEqual(app.buttons["done-4"].label, "Mark set done")
    }

    func testPickSeveralExercisesForPlan() {
        let app = launchWeek()
        app.buttons["Pick exercises"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        app.buttons["Deadlift"].tap()
        app.buttons["Front Squat"].tap()
        search.tap()
        search.typeText("Жим гантелей сидя\n")
        snap(app, "picker")
        XCTAssertEqual(app.buttons["picker-add"].label, "Add 3")
        app.buttons["picker-add"].tap()
        XCTAssertTrue(app.staticTexts["Deadlift"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Front Squat"].exists)
        XCTAssertTrue(app.staticTexts["Жим гантелей сидя"].exists)
        // Deadlift was done 3×3 last time: three empty sets ready to fill.
        XCTAssertTrue(app.buttons["set-3"].exists)
    }

    func testPoundsSwitch() {
        let app = launchWeek()
        app.tabBars.buttons["Timers"].tap()
        app.buttons["Settings"].tap()
        let lb = app.buttons["lb"]
        XCTAssertTrue(lb.waitForExistence(timeout: 5))
        lb.tap()
        snap(app, "settings-units")
        app.tabBars.buttons["Week"].tap()
        XCTAssertEqual(app.buttons["set-1"].label, "Set 1: 187.4 lb × 5")
        app.buttons["set-3"].tap()
        XCTAssertTrue(app.staticTexts["weight-value"].waitForExistence(timeout: 5))
        // lb steps by 5.
        app.buttons["weight-plus"].tap()
        XCTAssertEqual(label(app, "weight-value"), "187")
        snap(app, "editor-lb")
        app.buttons["editor-save"].tap()
        app.tabBars.buttons["Timers"].tap()
        app.buttons["kg"].tap()
    }

    func testProgressOpensExercise() {
        let app = launchWeek()
        app.tabBars.buttons["Progress"].tap()
        app.buttons.containing(.staticText, identifier: "Deadlift").firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Best set"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["130"].exists)
        snap(app, "deadlift")
    }
}

private extension XCUIElement {
    func clearAndType(_ text: String) {
        if let current = value as? String, !current.isEmpty, current != placeholderValue {
            typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        typeText(text)
    }
}
