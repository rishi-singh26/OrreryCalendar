//
//  OnboardingTests.swift
//  OrreryTests
//
//  When the Welcome and What's New sheets are due, and what they show.
//

import Foundation
import Testing
@testable import Orrery

@MainActor
struct OnboardingTests {

    private let defaults: UserDefaults

    init() {
        let suite = "OnboardingTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    /// A controller as one launch of `version` would make it.
    private func launch(_ version: String?, existingInstall: Bool = true) -> OnboardingController {
        let controller = OnboardingController(currentVersion: version, defaults: defaults)
        controller.prepare(isExistingInstall: existingInstall)
        return controller
    }

    private var stored: String? { defaults.string(forKey: AppStorageKeys.lastSeenOnboardingVersion) }

    @Test func newInstall_isWelcomed_untilItContinues() {
        #expect(launch("2026.1", existingInstall: false).pending == .welcome)
        // Quit without continuing: the store now exists.
        let second = launch("2026.1")
        #expect(second.pending == .welcome)

        second.finish()

        #expect(second.pending == nil)
        #expect(stored == "2026.1")
        #expect(launch("2026.1").pending == nil)
    }

    @Test func installFromBeforeTheSheet_seesWhatsNew_untilItContinues() {
        #expect(launch("2026.1").pending == .whatsNew)
        #expect(stored == nil)

        let second = launch("2026.1")
        #expect(second.pending == .whatsNew)
        second.finish()

        #expect(launch("2026.1").pending == nil)
    }

    @Test(arguments: ["2026.2", "2026.1.1", "2027.1"])
    func newerVersion_seesWhatsNew(version: String) {
        launch("2026.1").finish()

        #expect(launch(version).pending == .whatsNew)
    }

    @Test(arguments: ["2026.1", "2026.1.0", "2025.4"])
    func sameOrOlderVersion_showsNothing(version: String) {
        launch("2026.1").finish()

        #expect(launch(version).pending == nil)
    }

    @Test func unreadableVersion_showsNothing() {
        #expect(launch(nil, existingInstall: false).pending == nil)
        #expect(launch("beta").pending == nil)
        #expect(stored == nil)
    }

#if DEBUG
    @Test func reset_makesWelcomeDueAgain_nowAndAtTheNextLaunch() {
        let controller = launch("2026.1")
        controller.finish()

        controller.reset()

        #expect(controller.pending == .welcome)
        #expect(controller.presenterID == nil)
        #expect(launch("2026.1").pending == .welcome)
    }
#endif

    @Test func onlyOneWindowPresentsIt() {
        let controller = launch("2026.1")
        let first = UUID()
        let second = UUID()

        controller.claimPresentation(first)
        controller.claimPresentation(second)
        #expect(controller.presenterID == first)

        controller.releasePresentation(second)
        #expect(controller.presenterID == first)

        // Its window closed: another can take it, and it's still due.
        controller.releasePresentation(first)
        controller.claimPresentation(second)
        #expect(controller.presenterID == second)
        #expect(controller.pending == .whatsNew)
    }

    @Test func whatsNewShowsTheNewestReleaseUpToTheCurrentVersion() {
        func release(_ version: String) -> OnboardingRelease {
            OnboardingRelease(version: version, cards: [OnboardingCard(symbol: "star", title: version, subtitle: "")])
        }
        let releases = ["2026.3", "2026.1", "2026.2"].map(release)
        func title(_ version: String) -> String? {
            OnboardingContent.cards(for: .whatsNew, version: version, releases: releases).first?.title
        }

        #expect(title("2026.1") == "2026.1")
        #expect(title("2026.2.1") == "2026.2")
        #expect(title("2027.1") == "2026.3")
        #expect(OnboardingContent.cards(for: .welcome, version: "2027.1", releases: releases) == OnboardingContent.welcome)
    }
}
