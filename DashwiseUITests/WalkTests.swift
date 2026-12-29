import XCTest

/// Goes through the app the way a new driver would.
@MainActor final class WalkTests: XCTestCase {
    private func start(_ more: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-dwReset", "YES", "-dwStill", "YES", "-AppleLanguages", "(en-US)", "-AppleLocale", "en_US"] + more
        app.launch()
        return app
    }
    private func tap(_ e: XCUIElement, _ name: String, in app: XCUIApplication, line: UInt = #line) {
        XCTAssert(e.waitForExistence(timeout: 20), "\(name) is missing", line: line)
        var tries = 0
        while !e.isHittable, tries < 8 { app.swipeUp(velocity: .slow); tries += 1 }
        e.tap()
    }
    private func button(_ id: String, _ app: XCUIApplication, line: UInt = #line) { tap(app.buttons[id].firstMatch, id, in: app, line: line) }
    private func see(_ text: String, _ app: XCUIApplication, line: UInt = #line) {
        let e = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
        if !e.waitForExistence(timeout: 20) { XCTFail("\u{201C}\(text)\u{201D} is not on the screen: " + app.staticTexts.allElementsBoundByIndex.prefix(30).map(\.label).joined(separator: " | "), line: line) }
    }
    private func type(_ text: String, into id: String, _ app: XCUIApplication, line: UInt = #line) {
        let f = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ AND (elementType == %d OR elementType == %d)", id, XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue)).firstMatch
        tap(f, id, in: app, line: line); f.typeText(text)
    }

    /// First time: pick the car, see it, tap a light, read what to do, keep it, find it again.
    func testFirstTime() {
        let app = start()
        button("pick-nissan-altima-2019", app)
        button("version-unknown", app)
        see("Your dash", app)
        button("show-dash", app)
        button("lamp-oil", app)
        XCTAssertEqual(app.staticTexts["urgency"].waitForExistence(timeout: 20), true)
        see("Stop", app)
        button("back", app)
        button("all-lights", app)
        button("light-tire", app)
        see("What is it doing?", app)
        button("state-0", app)
        see("Take care of it", app)
        button("save", app)
        button("open-saved", app)
        type("After a cold night", into: "note", app)
        button("back", app)
        button("tab-garage", app)
        see("1 open warning", app)
    }

    /// In a hurry, without adding a car. Everything still answers, and says that it's general.
    func testNoCar() {
        let app = start()
        button("skip", app)
        button("all-lights", app)
        button("light-abs", app)
        see("General help", app)
        button("back", app); button("back", app)
        button("help", app)
        button("emergency-flat", app)
        see("flat", app)
        button("call", app)
        see("Emergency, 911", app)
    }

    /// A car whose manual we don't have.
    func testOtherCar() {
        let app = start()
        button("pick-other", app)
        type("2017", into: "year", app)
        button("make", app)
        app.buttons["Ford"].firstMatch.tap()
        type("Escape", into: "model", app)
        button("add-car", app)
        see("No manual yet", app)
        button("use-general", app)
        see("2017 Escape", app)
    }

    /// Words, then nonsense.
    func testDescribe() {
        let app = start(["-dwExample", "YES"])
        button("describe", app)
        type("yellow car with squiggly lines", into: "describe-field", app)
        XCTAssert(app.buttons["hit-slip"].waitForExistence(timeout: 10))
        button("back", app)
        button("describe", app)
        type("purple banana", into: "describe-field", app)
        see("No light matches that", app)
    }

    /// Photo, confirm, and the most urgent light comes first.
    func testPhoto() {
        let app = start(["-dwExample", "YES", "-dwPicture", "dash-oil-tire-skid"])
        button("photo", app)
        button("shutter", app)
        button("confirm", app)
        XCTAssert(app.staticTexts["ranked-title"].waitForExistence(timeout: 20))
        see("Stop now", app)
        XCTAssert(app.buttons["call"].exists)
    }

    /// Three lights, one cause, a few questions, keep it, and the page for the mechanic.
    func testThreeLightsToMechanic() {
        let app = start(["-dwExample", "YES"])
        button("lamp-abs", app)
        button("more-lights", app)
        button("light-slip", app)
        button("light-slipOff", app)
        button("chosen-done", app)
        XCTAssert(app.staticTexts["shared-title"].waitForExistence(timeout: 20))
        button("questions", app)
        for _ in 0..<8 where app.buttons["skip-question"].waitForExistence(timeout: 3) {
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer-'")).firstMatch.tap()
        }
        button("save", app)
        button("open-saved", app)
        XCTAssert(app.buttons["share-report"].waitForExistence(timeout: 20))
    }

    /// Everything about a car: history, fix, report, service, recalls, facts.
    func testGarage() {
        let app = start(["-dwExample", "YES"])
        button("tab-garage", app)
        button("car-Altima", app)
        button("history", app)
        button("incident", app)
        button("fixed", app)
        type("Broken sensor", into: "found", app)
        app.swipeDown()
        button("mark-fixed", app)
        see("Fixed on", app)
        button("incident-report", app)
        XCTAssert(app.buttons["share-report"].waitForExistence(timeout: 20))
        button("back", app); button("back", app); button("back", app)
        button("service", app)
        button("log-service", app)
        type("New wiper blades", into: "service-name", app)
        button("save-service", app)
        see("New wiper blades", app)
        button("back", app)
        button("facts", app)
        see("Tire", app)
    }

    /// Learning: tap the dash, the parts, the buttons, the hood, a question.
    func testLearn() {
        let app = start(["-dwExample", "YES"])
        button("tab-dash", app)
        button("startup", app); button("back", app)
        button("systems", app); button("system-skid", app); button("back", app); button("back", app)
        button("buttons", app); button("button-hazard", app); button("back", app); button("back", app)
        button("hood", app); button("back", app)
        button("tab-home", app)
        button("ask", app)
        type("How do I reset the tire light?", into: "ask-field", app)
        app.typeText("\n")
        XCTAssert(app.staticTexts["answer-title"].waitForExistence(timeout: 10))
    }

    /// Nothing allowed and no connection: still useful.
    func testRefusedAndOffline() {
        let app = start(["-dwExample", "YES", "-dwDenied", "YES", "-dwOffline", "YES"])
        button("photo", app)
        see("Choose a photo", app)
        button("close", app)
        button("describe", app)
        button("mic", app)
        see("microphone is turned off", app)
        button("back", app)
        button("tab-garage", app)
        button("car-Altima", app)
        button("recalls", app)
        see("No connection", app)
    }

    /// Very large letters: the main path still works.
    func testLargeText() {
        let app = start(["-dwExample", "YES", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        button("lamp-oil", app)
        XCTAssert(app.buttons["call"].waitForExistence(timeout: 20))
        button("back", app)
        button("tab-garage", app)
        button("car-Altima", app)
        button("history", app)
        button("incident", app)
        see("note", app)
    }

    /// Remove it all.
    func testErase() {
        let app = start(["-dwExample", "YES"])
        button("tab-garage", app)
        button("settings", app)
        button("erase", app)
        tap(app.buttons.matching(NSPredicate(format: "label == 'Erase everything' AND identifier != 'erase'")).firstMatch, "the button that confirms", in: app)
        see("No car here yet", app)
    }
}
