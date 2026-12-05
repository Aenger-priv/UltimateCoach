import XCTest

final class WorkoutFlowUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor
    func testClassicPlannedWorkoutShowsActualValuesAndCanCorrectConditioningAfterFinish() {
        checkPlannedWorkout(appearance: "classic", prefix: "classic", logConditioningBeforeFinish: false)
    }

    @MainActor
    func testNordicPlannedWorkoutShowsActualValuesAndOpensTheFinishedResultInProgress() {
        checkPlannedWorkout(appearance: "nordicClub", prefix: "nordic", logConditioningBeforeFinish: true)
    }

    @MainActor
    func testEarlyStartKeepsTheScheduledDateAndShowsActualActivitySeparately() {
        let app = workoutApp(fixture: "--workout-flow-early")
        app.launch()
        tap(app.buttons["Preview workout"], in: app)
        let scheduled = app.staticTexts["workoutScheduledDate"]
        XCTAssertTrue(scheduled.waitForExistence(timeout: 5))
        let scheduledText = scheduled.label
        XCTAssertTrue(scheduledText.hasPrefix("Scheduled: "))
        let startEarly = app.buttons["Start workout early"]
        tap(startEarly, in: app)
        let confirm = app.buttons["Start early"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        let actual = app.staticTexts["workoutActualDate"]
        XCTAssertTrue(actual.waitForExistence(timeout: 5))
        XCTAssertEqual(scheduled.label, scheduledText)
        XCTAssertTrue(actual.label.hasPrefix("Started: "))
        XCTAssertNotEqual(actual.label.dropFirst("Started: ".count), scheduledText.dropFirst("Scheduled: ".count))
        XCTAssertTrue(app.buttons["Log next set"].exists)
        capture("early-start-scheduled-and-actual", app: app)
    }

    @MainActor
    func testLastPendingConditioningCanBeLoggedBeforeCompletingWorkout() {
        let app = workoutApp(fixture: "--workout-flow-complete-lifts")
        app.launch()
        tap(app.buttons["Resume workout"], in: app)
        XCTAssertFalse(app.buttons["Log next set"].exists)
        let log = app.buttons.matching(identifier: "Log conditioning").firstMatch
        tap(log, in: app)
        recordConditioning(in: app)
        tap(app.buttons["Finish workout"], in: app)
        XCTAssertTrue(app.staticTexts["Workout complete"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Finish and save"].exists)
        XCTAssertTrue(app.staticTexts["10 of 10 sets saved"].exists)
        capture("nordic-full-summary", app: app)
    }

    @MainActor
    func testPoundReadbackMatchesTheWeightFieldForALoggedKilogramSet() {
        let app = workoutApp(fixture: "--rest-offer")
        if let unitsIndex = app.launchArguments.firstIndex(of: "-units_kg") {
            app.launchArguments[unitsIndex + 1] = "NO"
        }
        app.launch()
        tap(app.buttons["Resume workout"], in: app)
        tap(app.buttons["Log next set"], in: app)
        let weight = app.textFields["weightInput"]
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        let displayed = weight.value as? String ?? ""
        XCTAssertEqual(displayed.replacingOccurrences(of: ",", with: "."), "110.231")
        XCTAssertEqual(app.buttons["saveSet"].value as? String, "\(displayed) lb × 3 reps")
    }

    @MainActor
    func testFocusComparisonUsesActualMatchedSetsAndPersistsAcrossLaunches() {
        let app = workoutApp(fixture: "--workout-flow-progress")
        app.launchArguments.append("--reset-progress-focus")
        app.launch()
        app.launchArguments.removeLast()
        app.tabBars.buttons["Progress"].tap()
        let history = app.buttons["historyWorkout_2_1"]
        XCTAssertTrue(history.waitForExistence(timeout: 7))
        capture("nordic-progress-recent-result", app: app)
        let focus = app.descendants(matching: .any)["progressFocusLift"].firstMatch
        tap(focus, in: app)
        selectOption("Barbell Row · Barbell", app: app)
        if app.navigationBars["Focus lift"].exists { app.navigationBars.buttons["Progress"].tap() }

        assertRowComparison(in: app)
        capture("nordic-progress-selected-focus", app: app)
        tap(app.buttons["liftComparisonEvidence"], in: app)
        assertText(containing: "45 kg × 8 reps", in: app)
        assertText(containing: "45 kg × 9 reps", in: app)
        assertText(containing: "2 reps in reserve", in: app)
        capture("nordic-progress-comparison-evidence", app: app)

        app.terminate()
        app.launch()
        app.tabBars.buttons["Progress"].tap()
        assertRowComparison(in: app)
        tap(focus, in: app)
        selectOption("Latest available comparison", app: app)
        if app.navigationBars["Focus lift"].exists { app.navigationBars.buttons["Progress"].tap() }
        tap(app.buttons["exerciseTrend_Barbell Row_barbell"], in: app)
        let rawTrendDisclosure = app.buttons["rawTrendDisclosure"]
        reveal(rawTrendDisclosure, in: app)
        XCTAssertEqual(rawTrendDisclosure.value as? String, "Collapsed")
        rawTrendDisclosure.tap()
        XCTAssertEqual(rawTrendDisclosure.value as? String, "Expanded")
        reveal(app.buttons["exerciseTrendMetric"], in: app)
        let chart = app.descendants(matching: .any)["rawTrendChart"].firstMatch
        reveal(chart, in: app, interactive: false)
        XCTAssertTrue(app.staticTexts["latestTrendValue"].exists)
        capture("nordic-progress-populated-raw-chart", app: app)
    }

    @MainActor
    private func checkPlannedWorkout(appearance: String, prefix: String, logConditioningBeforeFinish: Bool) {
        let app = workoutApp(fixture: "--workout-flow", appearance: appearance)
        app.launch()
        let open = app.buttons["Open workout"]
        XCTAssertTrue(open.waitForExistence(timeout: 8))
        capture("\(prefix)-planned-today", app: app)
        tap(open, in: app)
        let firstLoad = app.buttons["reviewTarget_0"]
        XCTAssertTrue(firstLoad.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Review starting loads"].exists)
        reveal(firstLoad, in: app)
        capture("\(prefix)-starting-load-review", app: app)
        firstLoad.tap()
        let target = app.textFields["Target weight in kilograms"]
        XCTAssertTrue(target.waitForExistence(timeout: 5))
        XCTAssertEqual(target.value as? String, "50")
        replace(target, with: "55")
        tap(app.buttons["Save target weight"], in: app)

        tap(app.buttons["Start workout"], in: app)
        tap(app.buttons["Log next set"], in: app)
        let save = app.buttons["saveSet"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertEqual(save.label, "Save set 1")
        XCTAssertEqual(save.value as? String, "55 kg × 3 reps")
        capture("\(prefix)-logger-prefilled", app: app)

        let reps = app.descendants(matching: .any)["repsInput"].firstMatch
        reveal(reps, in: app)
        let increment = reps.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@ OR identifier CONTAINS[c] %@",
                                                           "Increment", "Increment")).firstMatch
        if increment.exists && increment.isHittable {
            increment.tap()
        } else {
            // SwiftUI can expose the Stepper as one adjustable element; tap the visible plus at its trailing edge.
            let x = app.frame.width - 60
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: x, dy: reps.frame.midY - app.frame.minY)).tap()
        }
        XCTAssertEqual(save.value as? String, "55 kg × 4 reps")
        let weight = app.textFields["weightInput"]
        reveal(weight, in: app, forward: false)
        replace(weight, with: "52")
        XCTAssertTrue(app.keyboards.keys["0"].exists)
        XCTAssertEqual(save.value as? String, "52 kg × 4 reps")
        XCTAssertTrue(save.isHittable)
        capture("\(prefix)-logger-actual-keyboard", app: app)
        save.tap()
        XCTAssertEqual(save.label, "Save set 2")
        XCTAssertTrue(app.buttons["Add 30 seconds"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Undo last set"].exists)
        capture("\(prefix)-logger-after-save", app: app)
        app.buttons["Done"].firstMatch.tap()

        let finish = app.buttons["Finish workout"]
        tap(finish, in: app)
        if logConditioningBeforeFinish {
            let finishOptions = app.sheets["Finish this workout?"]
            let conditioning = finishOptions.buttons.matching(identifier: "finishLogConditioning")
            XCTAssertTrue(conditioning.firstMatch.waitForExistence(timeout: 5))
            let log = conditioning.allElementsBoundByIndex.first(where: \.isHittable)
            XCTAssertNotNil(log)
            log?.tap()
            recordConditioning(in: app)
            tap(finish, in: app)
        }
        tap(app.buttons["Finish and save"], in: app)
        XCTAssertTrue(app.staticTexts["Finished early"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1 of 10 sets saved"].exists)
        if !logConditioningBeforeFinish {
            tap(app.buttons["Log conditioning"].firstMatch, in: app)
            recordConditioning(in: app)
            XCTAssertTrue(app.staticTexts["Finished early"].exists)
        }
        assertText(containing: "15 min conditioning saved", in: app)
        reveal(app.buttons["View Progress"], in: app, forward: false)
        capture("\(prefix)-partial-summary", app: app)
        tap(app.buttons["View Progress"], in: app, forward: false)
        XCTAssertTrue(app.navigationBars["Progress"].waitForExistence(timeout: 6))
        let history = app.buttons["historyWorkout_1_1"]
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        capture("\(prefix)-finished-result-in-progress", app: app)
        tap(history, in: app)
        XCTAssertTrue(app.staticTexts["Finished early"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["View Progress"].exists)
        tap(app.buttons["exerciseAction_0"], in: app)
        assertText(containing: "52 kg × 4 reps", in: app)
        if logConditioningBeforeFinish {
            app.buttons["Done"].firstMatch.tap()
            let nextTargets = app.staticTexts["Next workout targets"]
            reveal(nextTargets, in: app, interactive: false)
            assertText(containing: "50 kg · 3 sets of 3–5 reps", in: app)
            capture("\(prefix)-next-workout-targets", app: app)
        }
    }

    @MainActor
    private func workoutApp(fixture: String, appearance: String = "nordicClub") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", fixture, "-coach_appearance", appearance, "-units_kg", "YES",
                               "-adaptive_rest", "NO", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL"]
        return app
    }

    @MainActor
    private func assertRowComparison(in app: XCUIApplication) {
        let comparison = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "8 → 9 reps at 45 kg"))
            .firstMatch
        reveal(comparison, in: app)
        XCTAssertTrue(comparison.label.contains("Barbell Row"))
    }

    @MainActor
    private func recordConditioning(in app: XCUIApplication) {
        let minutes = app.textFields["Duration in minutes"]
        XCTAssertTrue(minutes.waitForExistence(timeout: 5))
        replace(minutes, with: "15")
        let meters = app.textFields["Distance in meters"]
        reveal(meters, in: app)
        replace(meters, with: "3000")
        tap(app.buttons["Save conditioning"], in: app)
        XCTAssertTrue(minutes.waitForNonExistence(timeout: 5))
    }

    @MainActor
    private func replace(_ field: XCUIElement, with value: String) {
        let previous = field.value as? String ?? ""
        let deletes = previous.allSatisfy(\.isNumber)
            ? String(repeating: XCUIKeyboardKey.delete.rawValue, count: previous.count) : ""
        field.tap()
        field.typeText(deletes + value)
        XCTAssertEqual(field.value as? String, value)
    }

    @MainActor
    private func assertText(containing phrase: String, in app: XCUIApplication) {
        let text = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", phrase)).firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5), "Expected to find \(phrase)")
    }

    @MainActor
    private func selectOption(_ label: String, app: XCUIApplication) {
        let direct = app.buttons[label]
        let row = app.buttons.containing(.staticText, identifier: label).firstMatch
        if direct.exists { tap(direct, in: app) }
        else if row.exists { tap(row, in: app) }
        else { tap(app.staticTexts[label], in: app) }
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication, forward: Bool = true) {
        reveal(element, in: app, forward: forward)
        element.tap()
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, forward: Bool = true,
                        interactive: Bool = true) {
        for _ in 0..<12 {
            let exists = element.exists
            if interactive && exists && element.isHittable { return }
            let bounds = app.frame
            let keyboard = app.keyboards.firstMatch
            let tabBar = app.tabBars.firstMatch
            let bottom = min(keyboard.exists ? keyboard.frame.minY : bounds.maxY - 48,
                             tabBar.exists && tabBar.isHittable ? tabBar.frame.minY : bounds.maxY - 48)
            let top = bounds.minY + 104
            let viewportHeight = max(bottom - top, 100)
            let origin = app.coordinate(withNormalizedOffset: .zero)
            let upper = origin.withOffset(CGVector(dx: bounds.width * 0.5,
                                                  dy: top - bounds.minY + viewportHeight * 0.35))
            let lower = origin.withOffset(CGVector(dx: bounds.width * 0.5,
                                                  dy: top - bounds.minY + viewportHeight * 0.68))
            let frame = exists ? element.frame : .zero
            let viewport = CGRect(x: bounds.minX, y: top, width: bounds.width, height: viewportHeight)
            let visible = viewport.intersection(frame)
            if !interactive, !frame.isEmpty, !visible.isNull, visible.height >= min(frame.height, viewport.height) * 0.8 {
                return
            }
            let scrollForward = frame.isEmpty ? forward : frame.midY >= top + viewportHeight * 0.5
            if scrollForward { lower.press(forDuration: 0.03, thenDragTo: upper) }
            else { upper.press(forDuration: 0.03, thenDragTo: lower) }
        }
        XCTFail("Could not reveal element: \(element)")
    }

    @MainActor
    private func capture(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
