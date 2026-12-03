import XCTest

final class AppearanceUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor
    func testAppearancePersistsWithoutChangingAnActiveWorkout() throws {
        let app = sampleWorkoutApp()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL"]
        app.launchArguments.append("--reset-appearance")
        app.launch()
        app.launchArguments.removeLast()
        let resume = app.buttons["Resume workout"]
        XCTAssertTrue(resume.waitForExistence(timeout: 8))
        XCTAssertEqual(openAppearance(app).value as? String, "Classic")
        app.tabBars.buttons["Today"].tap()

        let nordicHero = app.staticTexts["nordicWorkoutHero"]
        XCTAssertFalse(nordicHero.exists)
        capture("classic-today", app: app)
        resume.tap()
        let setsSaved = app.staticTexts["1 of 10 sets saved"]
        XCTAssertTrue(setsSaved.waitForExistence(timeout: 5))
        openLogger(app)
        let save = app.buttons["saveSet"]
        XCTAssertEqual(save.label, "Save set 2")
        XCTAssertTrue(app.staticTexts["3 sets of 3–5 reps"].exists)
        XCTAssertTrue(app.staticTexts["50 kg"].exists)
        let before = try countdown(app)
        capture("classic-logger", app: app)
        app.buttons["Done"].firstMatch.tap()
        app.navigationBars.buttons["Today"].tap()

        selectAppearance("Nordic Club", app: app)
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(nordicHero.waitForExistence(timeout: 5))
        capture("nordic-today", app: app)
        resume.tap()
        XCTAssertTrue(setsSaved.waitForExistence(timeout: 5))
        openLogger(app)
        XCTAssertEqual(save.label, "Save set 2")
        XCTAssertTrue(app.staticTexts["3 sets of 3–5 reps"].exists)
        XCTAssertTrue(app.staticTexts["50 kg"].exists)
        XCTAssertTrue(app.buttons["Suggested: add 30 seconds"].isHittable)
        let after = try countdown(app)
        XCTAssertLessThanOrEqual(abs((before.seconds - after.seconds) - Int(after.time - before.time)), 3)
        capture("nordic-logger", app: app)
        app.buttons["Done"].firstMatch.tap()

        app.buttons["Finish workout"].tap()
        app.buttons["Finish and save"].tap()
        let nordicSummary = app.staticTexts["nordicWorkoutSummary"]
        XCTAssertTrue(nordicSummary.waitForExistence(timeout: 5))
        XCTAssertTrue(setsSaved.exists)
        capture("nordic-summary", app: app)
        app.navigationBars.buttons["Today"].tap()

        selectAppearance("Classic", app: app)
        app.tabBars.buttons["Today"].tap()
        XCTAssertFalse(nordicHero.exists)
        app.buttons["View workout"].tap()
        XCTAssertTrue(app.staticTexts["Finished"].waitForExistence(timeout: 5))
        XCTAssertTrue(setsSaved.exists)
        XCTAssertFalse(nordicSummary.exists)
        capture("classic-summary", app: app)

        selectAppearance("Nordic Club", app: app)
        app.terminate()
        app.launch()
        XCTAssertTrue(nordicHero.waitForExistence(timeout: 8))
        XCTAssertEqual(openAppearance(app).value as? String, "Nordic Club")
        app.tabBars.buttons["Program"].tap()
        XCTAssertTrue(app.navigationBars["Program"].waitForExistence(timeout: 5))
        capture("nordic-program", app: app)
        app.tabBars.buttons["Progress"].tap()
        XCTAssertTrue(app.navigationBars["Progress"].waitForExistence(timeout: 5))
        capture("nordic-progress", app: app)
        selectAppearance("Classic", app: app)
        app.terminate()
        app.launch()
        XCTAssertTrue(resume.waitForExistence(timeout: 8))
        XCTAssertFalse(nordicHero.exists)
        XCTAssertEqual(openAppearance(app).value as? String, "Classic")
    }

    @MainActor
    func testClassicLoggerAtLargestTextKeepsRestAndLoggingActionsReachable() {
        checkLoggerAtLargestText(appearance: "classic", screenshotPrefix: "classic", enterWeightDuringRest: false)
    }

    @MainActor
    func testNordicLoggerAtLargestTextKeepsRestAndLoggingActionsReachable() {
        checkLoggerAtLargestText(appearance: "nordicClub", screenshotPrefix: "nordic", enterWeightDuringRest: true)
    }

    @MainActor
    private func checkLoggerAtLargestText(appearance: String, screenshotPrefix: String, enterWeightDuringRest: Bool) {
        let app = sampleWorkoutApp()
        app.launchArguments += ["-coach_appearance", appearance, "-UIPreferredContentSizeCategoryName",
                                "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let resume = app.buttons["Resume workout"]
        XCTAssertTrue(resume.waitForExistence(timeout: 8))
        makeHittable(resume, in: app)
        resume.tap()
        openLogger(app)

        let exercise = app.staticTexts["Single-Arm Dumbbell Row with Chest Support"]
        XCTAssertTrue(exercise.exists)
        let offer = app.buttons["Suggested: add 30 seconds"]
        let end = app.buttons["End rest"]
        XCTAssertTrue(offer.isHittable)
        XCTAssertTrue(end.isHittable)
        XCTAssertLessThanOrEqual(offer.frame.maxY, end.frame.minY + 1)
        let save = app.buttons["saveSet"]
        XCTAssertGreaterThanOrEqual(save.frame.height, 48)
        XCTAssertEqual(save.label, "Save set 2")
        capture("\(screenshotPrefix)-logger-largest-text-rest", app: app)

        offer.tap()
        XCTAssertTrue(app.buttons["Add 30 seconds"].waitForExistence(timeout: 5))
        if !enterWeightDuringRest {
            end.tap()
            XCTAssertTrue(end.waitForNonExistence(timeout: 5))
            XCTAssertTrue(exercise.isHittable)
            capture("\(screenshotPrefix)-logger-largest-text-exercise", app: app)
        }

        let effort = app.switches["Record reps in reserve"]
        makeHittable(effort, in: app)
        // At this size the switch row can count as hittable while its trailing control is under the save bar.
        for _ in 0..<4 where effort.frame.maxY + 12 > save.frame.minY {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 0.05,
                thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.52)))
        }
        if enterWeightDuringRest {
            effort.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        } else {
            effort.tap()
        }
        let effortHelp = app.staticTexts["How many more reps could you have done?"]
        XCTAssertTrue(effortHelp.waitForExistence(timeout: 5))
        XCTAssertEqual(effort.value as? String, "1")

        let weight = app.textFields["weightInput"]
        makeHittable(weight, in: app, scrollDown: false)
        XCTAssertEqual(weight.label, "Weight in kilograms")
        XCTAssertEqual(end.exists, enterWeightDuringRest)
        weight.tap()
        XCTAssertTrue(app.keyboards.keys["0"].waitForExistence(timeout: 5))
        XCTAssertTrue(weight.isHittable)
        app.keyboards.keys["0"].tap()
        XCTAssertTrue(save.isHittable)
        capture("\(screenshotPrefix)-logger-largest-text-keyboard", app: app)
        save.tap()
        XCTAssertEqual(save.label, "Save set 3")
        let undo = app.buttons["Undo last set"]
        XCTAssertTrue(undo.isHittable)
        XCTAssertFalse(undo.frame.intersects(save.frame))
        undo.tap()
        XCTAssertEqual(save.label, "Save set 2")

        if enterWeightDuringRest {
            makeHittable(end, in: app, scrollDown: false)
            end.tap()
            XCTAssertTrue(end.waitForNonExistence(timeout: 5))
            app.buttons["Done"].firstMatch.tap()
            openLogger(app)
            XCTAssertFalse(end.exists)
            XCTAssertTrue(exercise.isHittable)
            capture("\(screenshotPrefix)-logger-largest-text-exercise", app: app)
        }
    }

    @MainActor
    private func sampleWorkoutApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--rest-offer", "--long-exercise-name", "-adaptive_rest", "YES"]
        return app
    }

    @MainActor
    private func openAppearance(_ app: XCUIApplication) -> XCUIElement {
        if !app.navigationBars["Settings"].exists { app.tabBars.buttons["Settings"].tap() }
        let picker = app.buttons["coachAppearance"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        return picker
    }

    @MainActor
    private func selectAppearance(_ name: String, app: XCUIApplication) {
        let picker = openAppearance(app)
        picker.tap()
        let option = app.buttons[name]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
        XCTAssertEqual(picker.value as? String, name)
    }

    @MainActor
    private func openLogger(_ app: XCUIApplication) {
        let log = app.buttons["Log next set"]
        XCTAssertTrue(log.waitForExistence(timeout: 5))
        makeHittable(log, in: app)
        log.tap()
        XCTAssertTrue(app.buttons["saveSet"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func makeHittable(_ element: XCUIElement, in app: XCUIApplication, scrollDown: Bool = true) {
        for _ in 0..<8 where !element.isHittable {
            if scrollDown { app.swipeUp() } else { app.swipeDown() }
        }
        XCTAssertTrue(element.isHittable)
    }

    @MainActor
    private func countdown(_ app: XCUIApplication) throws -> (seconds: Int, time: TimeInterval) {
        let timer = app.descendants(matching: .any)["restCountdown"].firstMatch
        XCTAssertTrue(timer.waitForExistence(timeout: 5))
        XCTAssertEqual(timer.label, "Rest timer")
        let value = try XCTUnwrap(timer.value as? String)
        let seconds = try XCTUnwrap(Int(value.prefix(while: \.isNumber)))
        return (seconds, ProcessInfo.processInfo.systemUptime)
    }

    @MainActor
    private func capture(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
