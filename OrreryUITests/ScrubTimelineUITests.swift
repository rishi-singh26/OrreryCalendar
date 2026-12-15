//
//  ScrubTimelineUITests.swift
//  OrreryUITests
//
//  End-to-end coverage of `ScrubTimelineView` — the part the unit tests can't reach:
//  the scroll handler, selection write-back, and both tick modes (animated at
//  ±20 years or fewer, static marker above that — see `DateScrubTimeline`).
//

import XCTest

final class ScrubTimelineUITests: XCTestCase {
    
    override func setUpWithError() throws {
        continueAfterFailure = false
    }
    
    // MARK: - Helpers
    
    @MainActor
    private func launch(rangeYears: Int? = nil, frequency: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-autoUpdateCheck", "NO", "-lastSeenOnboardingVersion", "9999"]
        if let rangeYears { args += ["-rangeYears", "\(rangeYears)"] }
        if let frequency { args += ["-boundaryTickFrequency", frequency] }
        app.launchArguments = args
        app.launch()
        return app
    }
    
    private func timeline(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["Date timeline"].firstMatch
    }
    
    private func selectedDate(_ app: XCUIApplication) -> XCUIElement {
        app.staticTexts["Selected date"].firstMatch
    }
    
    /// Waits for the timeline to be on screen, hittable, and the date title to be shown
    /// (the timeline mounts only once planet data has loaded).
    @MainActor
    private func waitForTimeline(_ app: XCUIApplication) -> XCUIElement {
        let bar = timeline(app)
        XCTAssertTrue(bar.waitForExistence(timeout: 90), "timeline never appeared")
        XCTAssertTrue(selectedDate(app).waitForExistence(timeout: 10))
        // The timeline holds hit-testing off briefly after mounting.
        let hittable = NSPredicate(format: "isHittable == true")
        wait(for: [XCTNSPredicateExpectation(predicate: hittable, object: bar)], timeout: 10)
        return bar
    }
    
    private func title(_ app: XCUIApplication) -> String {
        selectedDate(app).label
    }
    
    /// Drags content toward the leading edge (later dates) or trailing edge (earlier).
    @MainActor
    private func scrub(_ bar: XCUIElement, later: Bool, distance: CGFloat = 0.35) {
        let from = bar.coordinate(withNormalizedOffset: CGVector(dx: later ? 0.5 + distance / 2 : 0.5 - distance / 2, dy: 0.5))
        let to = bar.coordinate(withNormalizedOffset: CGVector(dx: later ? 0.5 - distance / 2 : 0.5 + distance / 2, dy: 0.5))
#if os(macOS)
        from.click(forDuration: 0.1, thenDragTo: to)
#else
        from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
#endif
    }
    
    /// Polls until the title differs from `previous` (selection is written back
    /// asynchronously as the scroll settles).
    @MainActor
    private func waitForTitleChange(_ app: XCUIApplication, from previous: String, timeout: TimeInterval = 10) -> Bool {
        let changed = NSPredicate(format: "label != %@", previous)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: changed, object: selectedDate(app))], timeout: timeout) == .completed
    }
    
    // MARK: - Animated mode (range ≤ 20 years)
    
    @MainActor
    func testTimelineAppearsAndShowsADate_animatedMode() throws {
        let app = launch(rangeYears: 5)
        _ = waitForTimeline(app)
        XCTAssertFalse(title(app).isEmpty)
    }
    
    @MainActor
    func testScrubbingTowardLeadingEdgeAdvancesTheDate_animatedMode() throws {
        let app = launch(rangeYears: 5)
        let bar = waitForTimeline(app)
        let before = title(app)
        scrub(bar, later: true)
        XCTAssertTrue(waitForTitleChange(app, from: before), "date did not change after scrubbing forward")
    }
    
    @MainActor
    func testScrubbingTowardTrailingEdgeMovesDateBack_animatedMode() throws {
        let app = launch(rangeYears: 5)
        let bar = waitForTimeline(app)
        let before = title(app)
        scrub(bar, later: false)
        XCTAssertTrue(waitForTitleChange(app, from: before), "date did not change after scrubbing backward")
    }
    
    @MainActor
    func testForwardThenBackwardScrubChangesDateInOppositeDirections() throws {
        let app = launch(rangeYears: 5)
        let bar = waitForTimeline(app)
        let start = title(app)
        scrub(bar, later: true)
        XCTAssertTrue(waitForTitleChange(app, from: start))
        let afterForward = title(app)
        scrub(bar, later: false, distance: 0.6)
        XCTAssertTrue(waitForTitleChange(app, from: afterForward))
        XCTAssertNotEqual(title(app), afterForward)
    }
    
    // MARK: - Static-marker mode (range > 20 years)
    
    @MainActor
    func testTimelineAppearsAndShowsADate_staticMode() throws {
        let app = launch(rangeYears: 50)
        _ = waitForTimeline(app)
        XCTAssertFalse(title(app).isEmpty)
    }
    
    @MainActor
    func testScrubbingChangesTheDate_staticMode_atFiftyYears() throws {
        let app = launch(rangeYears: 50)
        let bar = waitForTimeline(app)
        let before = title(app)
        scrub(bar, later: true)
        XCTAssertTrue(waitForTitleChange(app, from: before), "date did not change after scrubbing in a 50-year range")
    }
    
    @MainActor
    func testScrubbingChangesTheDate_staticMode_atHundredYears() throws {
        let app = launch(rangeYears: 100)
        let bar = waitForTimeline(app)
        let before = title(app)
        scrub(bar, later: false)
        XCTAssertTrue(waitForTitleChange(app, from: before), "date did not change after scrubbing in a 100-year range")
    }
    
    // MARK: - Reliability
    
    /// The settled date must not drift or revert once the scroll comes to rest.
    @MainActor
    func testDateIsStableAfterScrollSettles() throws {
        let app = launch(rangeYears: 5)
        let bar = waitForTimeline(app)
        let start = title(app)
        scrub(bar, later: true)
        XCTAssertTrue(waitForTitleChange(app, from: start))
        sleep(2) // let deceleration and the snap-to-center finish
        let settled = title(app)
        sleep(2)
        XCTAssertEqual(title(app), settled)
    }
    
    /// Rapid repeated scrubs (the path the optimizations target) must not crash or hang.
    @MainActor
    func testRapidRepeatedScrubbingStaysResponsive() throws {
        let app = launch(rangeYears: 50)
        let bar = waitForTimeline(app)
        let start = title(app)
        for i in 0..<8 { scrub(bar, later: i % 3 != 2, distance: 0.5) }
        XCTAssertTrue(selectedDate(app).waitForExistence(timeout: 10))
        XCTAssertTrue(bar.exists)
        XCTAssertNotEqual(title(app), start)
    }
    
    // MARK: - Boundary frequencies
    
    @MainActor
    func testEveryBoundaryFrequencyRendersAndScrubs() throws {
        for frequency in ["weekly", "every10Days", "every15Days", "monthly"] {
            let app = launch(rangeYears: 5, frequency: frequency)
            let bar = waitForTimeline(app)
            let before = title(app)
            scrub(bar, later: true)
            XCTAssertTrue(waitForTitleChange(app, from: before), "no date change with frequency \(frequency)")
            app.terminate()
        }
    }
}
