//
//  OrreryUITests.swift
//  OrreryUITests
//
//  Created by Rishi Singh on 02/09/26.
//

import XCTest

final class OrreryUITests: XCTestCase {
    
    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.
        
        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false
        
        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }
    
    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }
    
    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        // The main screen, whatever this device has stored about onboarding.
        app.launchArguments = ["-lastSeenOnboardingVersion", "9999"]
        app.launch()
        
        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // XCUIAutomation Documentation
        // https://developer.apple.com/documentation/xcuiautomation
    }
    
    /// Regression test: on a fresh launch the Auto Play speed notch must reflect the saved
    /// speed, not the first slot ("1D"). The launch argument sets `autoPlayRate` for this
    /// run only (it goes in the argument domain of `UserDefaults`, which `@AppStorage` reads).
    @MainActor
    func testAutoPlaySpeedNotchShowsSavedSpeedOnLaunch() throws {
        let app = XCUIApplication()
        // No sheet in the way: no update, whatever the App Store lists, and no Welcome.
        app.launchArguments = ["-autoPlayRate", "month1", "-autoUpdateCheck", "NO", "-lastSeenOnboardingVersion", "9999"]
        app.launch()
        
        let play = app.buttons["Auto play"]
        XCTAssertTrue(play.waitForExistence(timeout: 30))
        // The button stays disabled until the planet data has loaded.
        let isEnabled = NSPredicate(format: "isEnabled == true")
        wait(for: [XCTNSPredicateExpectation(predicate: isEnabled, object: play)], timeout: 60)
        play.tap()
        
        // The notch is only exposed to accessibility while playing.
        let notch = app.descendants(matching: .any)["Auto play speed"]
        XCTAssertTrue(notch.waitForExistence(timeout: 10))
        XCTAssertEqual(notch.value as? String, "1 Month per Sec")
        
        play.tap() // pause
    }
    
    /// "Not Now" on the update sheet keeps it away on the next launch. The update is
    /// simulated (a DEBUG launch argument), so this doesn't depend on the App Store.
    @MainActor
    func testDismissedUpdateStaysAwayOnNextLaunch() throws {
        let app = XCUIApplication()
        let simulate = ["-simulateAppUpdateAfter", "0", "-autoUpdateCheck", "YES", "-lastSeenOnboardingVersion", "9999"]
        // Hides any dismissal an earlier run stored.
        app.launchArguments = simulate + ["-dismissedUpdateVersion", "none"]
        app.launch()
        
        let notNow = app.buttons["Not Now"]
        XCTAssertTrue(notNow.waitForExistence(timeout: 30))
        // A press during the sheet's presentation animation is lost.
        sleep(2)
#if os(macOS)
        notNow.click() // `tap()` is the Touch Bar gesture on macOS.
#else
        notNow.tap()
#endif
        XCTAssertTrue(notNow.waitForNonExistence(timeout: 5))
        
        app.terminate()
        app.launchArguments = simulate
        app.launch()
        // Also guards against macOS failing to restore the window, which happens if the
        // type of the `WindowGroup`'s content isn't stable between launches.
        XCTAssertTrue(app.buttons["Auto play"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["Not Now"].waitForExistence(timeout: 8))
    }
    
    /// Continue on the What's New sheet keeps it away on the next launch.
    @MainActor
    func testContinuedOnboardingStaysAwayOnNextLaunch() throws {
        let app = XCUIApplication()
        // As if the version last seen were an old one.
        app.launchArguments = ["-lastSeenOnboardingVersion", "0", "-autoUpdateCheck", "NO"]
        app.launch()
        
        let title = app.staticTexts["What's New in Orrery"]
        XCTAssertTrue(title.waitForExistence(timeout: 30))
        // Taps are ignored until the sheet's parts have appeared.
        sleep(3)
#if os(macOS)
        app.buttons["Continue"].click()
#else
        app.buttons["Continue"].tap()
#endif
        XCTAssertTrue(title.waitForNonExistence(timeout: 5))
        
        app.terminate()
        app.launchArguments = ["-autoUpdateCheck", "NO"]
        app.launch()
        XCTAssertTrue(app.buttons["Auto play"].waitForExistence(timeout: 30))
        XCTAssertFalse(title.waitForExistence(timeout: 5))
    }
    
    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            let app = XCUIApplication()
            app.launchArguments = ["-lastSeenOnboardingVersion", "9999"]
            app.launch()
        }
    }
}
