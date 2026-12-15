//
//  AppLinks.swift
//  Orrery
//
//  Centralized app identifiers and external URLs, shared by About, Acknowledgements
//  and Onboarding.
//

import Foundation

enum AppLinks {
    static let appStoreID = "6808097388"
    static let reviewURL = URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")!
    static let feedbackURL = URL(string: "https://letterbird.co/orrery")!
    static let websiteURL = URL(string: "https://orrery.rishisingh.in")!
    static let privacyPolicyURL = URL(string: "https://orrery.rishisingh.in/privacy-policy.html")!
    static let termsOfServiceURL = URL(string: "https://orrery.rishisingh.in/terms-of-service.html")!
    static let sourceCodeURL = URL(string: "https://github.com/rishi-singh26/OrreryCalendar-SwiftUI")!
    static let licenseURL = URL(string: "https://github.com/rishi-singh26/OrreryCalendar-SwiftUI/blob/main/LICENSE")!
}
