//
//  OnboardingController.swift
//  Orrery
//
//  Decides whether the Welcome or What's New sheet is due, and which window shows it.
//

import Foundation
import Observation

enum OnboardingKind: String, Identifiable {
    /// The first launch after installing.
    case welcome
    /// The first launch of a newer version.
    case whatsNew

    var id: String { rawValue }
}

@MainActor
@Observable
final class OnboardingController {
    static let shared = OnboardingController()

    /// The sheet the user hasn't continued past yet.
    private(set) var pending: OnboardingKind?
    /// The one window presenting `pending`, so several windows don't each show it.
    private(set) var presenterID: UUID?

    let currentVersion: String?
    private let defaults: UserDefaults

    init(
        currentVersion: String? = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
        defaults: UserDefaults = .standard
    ) {
        self.currentVersion = currentVersion
        self.defaults = defaults
    }

    /// Call once, at launch. `isExistingInstall` tells a new user apart from one updating
    /// from a version that didn't record what it had shown.
    ///
    /// The stored value is the last version continued past, or empty while a new user
    /// hasn't continued past Welcome.
    func prepare(isExistingInstall: Bool) {
        pending = nil
        guard let current = currentVersion.flatMap(AppVersion.init) else { return }

        guard let seen = defaults.string(forKey: AppStorageKeys.lastSeenOnboardingVersion) else {
            if isExistingInstall {
                pending = .whatsNew
            } else {
                // Still Welcome if the app is quit now, when the store will exist.
                defaults.set("", forKey: AppStorageKeys.lastSeenOnboardingVersion)
                pending = .welcome
            }
            return
        }
        if seen.isEmpty {
            pending = .welcome
        } else if let seen = AppVersion(seen), seen < current {
            pending = .whatsNew
        }
    }

    func claimPresentation(_ id: UUID) {
        guard pending != nil, presenterID == nil else { return }
        presenterID = id
    }

    func releasePresentation(_ id: UUID) {
        if presenterID == id { presenterID = nil }
    }

    /// Call when the user presses Continue. Until then the sheet is due at every launch.
    func finish() {
        defaults.set(currentVersion, forKey: AppStorageKeys.lastSeenOnboardingVersion)
        pending = nil
        presenterID = nil
    }

#if DEBUG
    /// Goes back to a new install that hasn't continued past Welcome, which makes the sheet
    /// due straight away.
    func reset() {
        defaults.set("", forKey: AppStorageKeys.lastSeenOnboardingVersion)
        pending = .welcome
        presenterID = nil
    }
#endif
}
