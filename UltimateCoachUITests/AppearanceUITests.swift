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
        XCTAssertTrue(app.staticTexts["Finished early"].waitForExistence(timeout: 5))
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

        let exercise = app.staticTexts["loggerExerciseTitle"]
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
            assertTitleReadable(exercise, above: save, app: app)
            capture("\(screenshotPrefix)-logger-largest-text-exercise", app: app)
        }

        let effort = app.switches["Record reps in reserve"]
        revealLoggerControl(effort, at: 0.92, above: save, app: app)
        // Tap the switch track instead of the center of its multiline label.
        effort.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let effortHelp = app.staticTexts["How many more reps could you have done?"]
        XCTAssertTrue(effortHelp.waitForExistence(timeout: 5))
        XCTAssertEqual(effort.value as? String, "1")

        let weight = app.textFields["weightInput"]
        revealLoggerControl(weight, at: 0.32, above: save, app: app)
        XCTAssertEqual(weight.label, "Weight in kilograms")
        XCTAssertEqual(end.exists, enterWeightDuringRest)
        weight.coordinate(withNormalizedOffset: CGVector(dx: 0.32, dy: 0.5)).tap()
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
            revealLoggerControl(end, at: 0.5, above: save, app: app)
            let endFrame = end.frame
            let tapY = endFrame.midY
            XCTAssertGreaterThan(tapY, app.navigationBars["Set log"].frame.maxY)
            XCTAssertLessThan(tapY, save.frame.minY)
            XCTAssertTrue(end.isHittable)
            capture("\(screenshotPrefix)-logger-largest-text-before-end-rest", app: app)
            end.tap()
            XCTAssertTrue(end.waitForNonExistence(timeout: 5))
            capture("\(screenshotPrefix)-logger-largest-text-after-end-rest", app: app)
            app.buttons["Done"].firstMatch.tap()
            openLogger(app)
            XCTAssertFalse(end.exists)
            assertTitleReadable(exercise, above: save, app: app)
            capture("\(screenshotPrefix)-logger-largest-text-exercise", app: app)
        }
    }

    @MainActor
    private func revealLoggerControl(_ control: XCUIElement, at offsetX: CGFloat,
                                     above save: XCUIElement, app: XCUIApplication) {
        XCTAssertTrue(control.exists)
        let top = app.navigationBars["Set log"].frame.maxY + 6
        let bottom = save.frame.minY - 6
        let viewport = CGRect(x: app.frame.minX, y: top, width: app.frame.width, height: bottom - top)
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let center = origin.withOffset(CGVector(dx: viewport.midX - app.frame.minX, dy: viewport.midY - app.frame.minY))
        let maxDrag = viewport.height * 0.39
        for _ in 0..<16 {
            let frame = control.frame
            let touchPoint = CGPoint(x: frame.minX + frame.width * offsetX, y: frame.midY)
            if !frame.isEmpty, viewport.insetBy(dx: 4, dy: 26).contains(touchPoint) { return }
            let drag = min(max(viewport.midY - touchPoint.y, -maxDrag), maxDrag)
            let destination = center.withOffset(CGVector(dx: 0, dy: drag))
            center.press(forDuration: 0.05, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 0.15)
        }
        XCTFail("Logger control \(control) at \(control.frame) could not be reached inside \(viewport)")
    }

    @MainActor
    private func assertTitleReadable(_ title: XCUIElement, above save: XCUIElement, app: XCUIApplication) {
        XCTAssertTrue(title.exists)
        XCTAssertEqual(title.label, "Single-Arm Dumbbell Row with Chest Support")
        let toolbar = app.navigationBars["Set log"]
        let top = max(toolbar.frame.maxY, app.frame.minY)
        let available = CGRect(x: app.frame.minX, y: top, width: app.frame.width, height: save.frame.minY - top)
        XCTAssertGreaterThan(available.height, 0)
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let lower = origin.withOffset(CGVector(dx: available.midX - app.frame.minX,
                                              dy: available.minY - app.frame.minY + available.height * 0.75))
        let upper = origin.withOffset(CGVector(dx: available.midX - app.frame.minX,
                                              dy: available.minY - app.frame.minY + available.height * 0.25))
        // A static title is readable through the scroll viewport; it does not need a tappable point.
        for _ in 0..<6 {
            let frame = title.frame
            let visible = available.intersection(frame)
            if frame.height > 0, !visible.isNull, visible.width >= frame.width * 0.97,
               visible.height >= min(available.height, frame.height) * 0.9 { return }
            if frame.midY > available.midY { lower.press(forDuration: 0.02, thenDragTo: upper) }
            else { upper.press(forDuration: 0.02, thenDragTo: lower) }
        }
        XCTFail("Exercise title was not readable after scrolling. Title frame: \(title.frame), " +
                "logger viewport: \(available)")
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
    private func makeHittable(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<8 where !element.isHittable {
            app.swipeUp()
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
