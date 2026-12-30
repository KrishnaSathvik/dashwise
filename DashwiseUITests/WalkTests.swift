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
        // What is further down a long list only exists once it is scrolled to.
        var tries = 0
        while !e.waitForExistence(timeout: tries == 0 ? 12 : 2), tries < 6 { app.swipeUp(velocity: .slow); tries += 1 }
        XCTAssert(e.exists, "\(name) is missing", line: line)
        tries = 0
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

    private func saying(_ words: String, _ app: XCUIApplication, line: UInt = #line) {
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", words)).firstMatch, words, in: app, line: line)
    }
    private func fine(_ e: XCUIElement, line: UInt = #line) { XCTAssert(e.waitForExistence(timeout: 20), line: line) }

    /// A light is on right now: skip the setup, tap the light, get the answer, keep it, find it again.
    func testSkipSetup() {
        let app = start()
        button("skip", app)
        button("lamp-engine", app)
        see("Is it this one?", app)
        button("state-0", app)
        see("Get it checked right away", app)
        see("Only to get it checked", app)
        see("General help", app)
        button("save", app)
        see("It\u{2019}s here when you talk to a mechanic", app)
        button("done", app)
        button("tab-saved", app)
        button("saved-item", app)
        see("You saw it", app)
        button("item-report", app)
        fine(app.buttons["share-report"])
    }

    /// Choose the car first, then a light, a note, and it is still there later.
    func testChooseCar() {
        let app = start()
        button("pick-nissan-altima-2019", app)
        button("version-unknown", app)
        see("2019 Altima", app)
        button("all-lights", app)
        button("light-tire", app)
        see("Is it this one?", app)
        button("state-0", app)
        see("Pull over and check your tires", app)
        see("Stop somewhere safe first", app)
        button("save", app)
        type("After a cold night", into: "note", app)
        app.swipeDown()
        button("done", app)
        button("tab-saved", app)
        button("saved-item", app)
        let note = app.descendants(matching: .any).matching(identifier: "note").firstMatch
        fine(note)
        XCTAssertEqual(note.value as? String, "After a cold night")
    }

    /// The same light flashing means something else: stop, and help is right there.
    func testFlashing() {
        let app = start(["-dwExample", "YES"])
        button("lamp-engine", app)
        saying("it\u{2019}s flashing", app)
        see("Stop now", app)
        fine(app.buttons["call"])
        fine(app.buttons["send-location"])
        button("call", app)
        see("Emergency, 911", app)
    }

    /// Not sure what it's doing: first how to tell, and only then the careful answer, which says why.
    func testNotSure() {
        let app = start(["-dwExample", "YES"])
        button("lamp-engine", app)
        button("state-unsure", app)
        see("Is it flashing?", app)
        XCTAssertFalse(app.staticTexts["Stop now"].exists)
        button("flash-yes", app)
        see("Stop now", app)
        button("back", app)
        button("flash-unsure", app)
        see("careful advice", app)
        see("It may be flashing", app)
        button("steady-after-all", app)
        see("Get it checked soon", app)
        button("back", app)
        button("flash-no", app)
        see("Yes, for now", app)
        button("back", app); button("back", app)
        button("state-0", app)
        see("If it starts flashing", app)
        see("Yes, for now", app)
    }

    /// Not that one: the others are one tap away, and finding one goes on the same way.
    func testWrongLight() {
        let app = start(["-dwExample", "YES"])
        button("lamp-abs", app)
        button("other-lights", app)
        button("light-slip", app)
        see("Is it this one?", app)
    }

    /// Dashwise doesn't know how the car is, so no screen may say so.
    func testNeverJudgesTheCar() {
        let app = start(["-dwExample", "YES"])
        func check(_ place: String) {
            for bad in ["open warning", "no warnings", "all good", "is fine", "overdue", "coming up", "healthy", "no problems", "still open", "it\u{2019}s fixed", "marked fixed"] {
                let e = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", bad)).firstMatch
                XCTAssertFalse(e.exists, "\(place) says \u{201C}\(bad)\u{201D}")
            }
        }
        see("What light", app); check("Home")
        button("tab-saved", app); see("ready for when", app); check("Saved")
        button("saved-item", app); check("A saved light")
        button("back", app)
        button("tab-home", app)
        button("car-switch", app); see("Look after it", app); check("Your car")
        button("service", app); see("The plan in the manual", app); check("Service")
        button("back", app)
        button("facts", app); see("What to use", app); check("What to use")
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
        see("manual yet", app)
        button("use-general", app)
        see("2017 Escape", app)
        button("all-lights", app)
        button("light-abs", app)
        button("state-0", app)
        see("General help", app)
    }

    /// Words, then nonsense.
    func testDescribe() {
        let app = start(["-dwExample", "YES"])
        button("describe", app)
        type("yellow car with squiggly lines", into: "describe-field", app)
        button("hit-slip", app)
        see("Is it this one?", app)
        button("back", app); button("back", app)
        button("describe", app)
        type("purple banana", into: "describe-field", app)
        see("No light matches that", app)
    }

    /// Photo, confirm, and the most urgent light comes first.
    func testPhoto() {
        let app = start(["-dwExample", "YES", "-dwPicture", "dash-oil-tire-skid"])
        button("photo", app)
        button("shutter", app)
        // Reading a photo takes a slow Mac much longer than a phone.
        XCTAssert(app.buttons["confirm"].waitForExistence(timeout: 90))
        button("confirm", app)
        fine(app.staticTexts["ranked-title"])
        see("Stop now", app)
        fine(app.buttons["call"])
    }

    /// Three lights, one cause, a few questions, keep it, and the page for the mechanic.
    func testThreeLightsToMechanic() {
        let app = start(["-dwExample", "YES"])
        button("lamp-abs", app)
        button("more-lights", app)
        button("light-slip", app)
        button("light-slipOff", app)
        button("chosen-done", app)
        fine(app.staticTexts["shared-title"])
        see("Can I keep driving?", app)
        fine(app.buttons["call"]); fine(app.buttons["save"])
        button("questions", app)
        for _ in 0..<8 where app.buttons["skip-question"].waitForExistence(timeout: 3) {
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer-'")).firstMatch.tap()
        }
        button("save", app)
        button("item-report", app)
        fine(app.buttons["share-report"])
    }

    /// Behind the car's name: service, what to use, and the driver's own notes about a repair.
    func testCar() {
        let app = start(["-dwExample", "YES"])
        button("car-switch", app)
        button("service", app)
        button("log-service", app)
        type("New wiper blades", into: "service-name", app)
        button("save-service", app)
        see("New wiper", app)
        button("back", app)
        button("facts", app)
        see("Tire", app)
        button("back", app)
        button("use-RAV4", app)
        see("2024 Toyota RAV4", app)
        button("back", app)
        button("tab-saved", app)
        button("saved-item", app)
        button("add-mechanic", app)
        type("Loose fuel cap", into: "found", app)
        app.swipeDown()
        button("item-report", app)
        fine(app.buttons["share-report"])
    }

    /// Learning: the dials, the parts, the buttons, the hood, a question.
    func testLearn() {
        let app = start(["-dwExample", "YES"])
        button("car-switch", app)
        button("learn", app)
        button("dash", app); button("part-fuel", app); button("back", app)
        button("startup", app); button("back", app)
        button("systems", app); button("system-skid", app); button("back", app); button("back", app)
        button("buttons", app); button("button-hazard", app); button("back", app); button("back", app)
        button("hood", app); button("back", app)
        button("ask", app)
        type("How do I reset the tire light?", into: "ask-field", app)
        app.typeText("\n")
        fine(app.staticTexts["answer-title"])
    }

    /// Words on the screen: the ones that can't wait are on top, and Done leads straight home. A smell says if you can drive on.
    func testWordsOnTheScreen() {
        let app = start(["-dwExample", "YES"])
        button("messages", app)
        see("Stop for these", app)
        type("low oil", into: "message-field", app)
        saying("Low Oil Pressure", app)
        see("Stop now", app)
        button("close-answer", app)
        see("What light", app)
        button("symptoms", app)
        button("sense-smell", app)
        saying("Exhaust smell", app)
        see("Can I keep driving", app)
        see("Only with all windows open", app)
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
        button("tab-help", app)
        button("emergency-flat", app)
        see("flat", app)
        button("back", app)
        button("tab-home", app)
        button("car-switch", app)
        button("recalls", app)
        see("No connection", app)
    }

    /// Very large letters: the main path still works.
    func testLargeText() {
        let app = start(["-dwExample", "YES", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        button("lamp-engine", app)
        saying("it\u{2019}s flashing", app)
        fine(app.buttons["call"])
        button("back", app); button("back", app)
        button("tab-saved", app)
        button("saved-item", app)
        see("note", app)
    }

    /// Remove it all.
    func testErase() {
        let app = start(["-dwExample", "YES"])
        button("settings", app)
        button("erase", app)
        tap(app.buttons.matching(NSPredicate(format: "label == 'Erase everything' AND identifier != 'erase'")).firstMatch, "the button that confirms", in: app)
        see("Choose your car", app)
        button("tab-saved", app)
        see("Nothing here yet", app)
    }
}
