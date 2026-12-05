import XCTest

final class UltimateCoachUITestsLaunchTests: XCTestCase {
    @MainActor
    func testLargeTextLoggerCanSave() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "-coach_appearance", "classic", "-UIPreferredContentSizeCategoryName",
                               "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let start = app.buttons["createCycle"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        for _ in 0..<12 where !start.isHittable { app.swipeUp() }
        start.tap()
        XCTAssertTrue(app.buttons["Open workout"].waitForExistence(timeout: 5))
        if !app.buttons["Open workout"].isHittable { app.swipeUp() }
        app.buttons["Open workout"].tap()
        let workoutStart = app.buttons["Start workout"]
        for _ in 0..<12 where !workoutStart.isHittable { app.swipeUp() }
        XCTAssertTrue(workoutStart.isHittable)
        workoutStart.tap()
        let log = app.buttons["Log next set"]
        for _ in 0..<4 where !log.isHittable { app.swipeUp() }
        XCTAssertTrue(log.isHittable)
        log.tap()
        XCTAssertTrue(app.buttons["saveSet"].waitForExistence(timeout: 5))
        let entry = app.textFields["weightInput"]
        for _ in 0..<4 where !entry.isHittable { app.swipeUp() }
        XCTAssertTrue(entry.isHittable)
        app.swipeUp()
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Dark logger at largest text size"
        attachment.lifetime = .keepAlways
        add(attachment)
        app.buttons["saveSet"].tap()
        XCTAssertEqual(app.buttons["saveSet"].label, "Save set 2")
        let undo = app.buttons["Undo last set"]
        XCTAssertTrue(undo.isHittable)
        XCTAssertFalse(undo.frame.intersects(app.buttons["saveSet"].frame))
        let timerAttachment = XCTAttachment(screenshot: app.screenshot())
        timerAttachment.name = "Rest timer and quick logger at largest text size"
        timerAttachment.lifetime = .keepAlways
        add(timerAttachment)
        undo.tap()
        XCTAssertEqual(app.buttons["saveSet"].label, "Save set 1")
    }
}
