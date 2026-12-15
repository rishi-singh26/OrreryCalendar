//
//  ExternalLinkConfirmationTests.swift
//  OrreryTests
//
//  Which links need confirming, the order of the alert's buttons, and what each button does.
//

import Testing
import Foundation
@testable import Orrery

struct ExternalLinkPolicyTests {
    @Test(arguments: [
        "https://orrery.rishisingh.in",
        "http://example.com/path?q=1",
        "HTTPS://Example.com",
    ])
    func webLinksNeedConfirmation(_ string: String) throws {
        let url = try #require(URL(string: string))
        #expect(ExternalLinkPolicy.requiresConfirmation(url))
    }

    @Test(arguments: [
        "mailto:someone@example.com",
        "tel:+15555555",
        "file:///tmp/a.txt",
        "orrery://planet/mars",
        "https:",
        "example.com",
    ])
    func otherLinksDoNot(_ string: String) throws {
        let url = try #require(URL(string: string))
        #expect(!ExternalLinkPolicy.requiresConfirmation(url))
    }

    @Test(arguments: [
        AppLinks.reviewURL, AppLinks.feedbackURL, AppLinks.websiteURL,
        AppLinks.privacyPolicyURL, AppLinks.termsOfServiceURL,
        AppLinks.sourceCodeURL, AppLinks.licenseURL,
    ])
    func appLinksNeedConfirmation(_ url: URL) {
        #expect(ExternalLinkPolicy.requiresConfirmation(url))
    }

    @Test func buttonsAreCopyOpenCancel() {
        #expect(ExternalLinkPolicy.buttonOrder == [.copy, .open, .cancel])
    }
}

@MainActor
struct ExternalLinkConfirmerTests {
    private final class Recorder {
        var copied: [URL] = []
        var opened: [URL] = []
    }

    private func make() -> (ExternalLinkConfirmer, Recorder) {
        let recorder = Recorder()
        let confirmer = ExternalLinkConfirmer(actions: ExternalLinkActions(
            copy: { recorder.copied.append($0) },
            open: { recorder.opened.append($0) }
        ))
        return (confirmer, recorder)
    }

    private let web = URL(string: "https://orrery.rishisingh.in")!

    @Test func holdsWebLinkAndOpensNothing() {
        let (confirmer, recorder) = make()
        #expect(confirmer.intercept(web))
        #expect(confirmer.pendingURL == web)
        #expect(recorder.opened.isEmpty && recorder.copied.isEmpty)
    }

    @Test func leavesOtherLinksToTheSystem() throws {
        let (confirmer, _) = make()
        #expect(!confirmer.intercept(try #require(URL(string: "mailto:a@b.com"))))
        #expect(confirmer.pendingURL == nil)
    }

    @Test func copyOnlyCopies() {
        let (confirmer, recorder) = make()
        _ = confirmer.intercept(web)
        confirmer.perform(.copy)
        #expect(recorder.copied == [web])
        #expect(recorder.opened.isEmpty)
        #expect(confirmer.pendingURL == nil)
    }

    @Test func openOnlyOpens() {
        let (confirmer, recorder) = make()
        _ = confirmer.intercept(web)
        confirmer.perform(.open)
        #expect(recorder.opened == [web])
        #expect(recorder.copied.isEmpty)
        #expect(confirmer.pendingURL == nil)
    }

    @Test func cancelDoesNothing() {
        let (confirmer, recorder) = make()
        _ = confirmer.intercept(web)
        confirmer.perform(.cancel)
        #expect(recorder.opened.isEmpty && recorder.copied.isEmpty)
        #expect(confirmer.pendingURL == nil)
    }

    @Test func requestConfirmsWebLinksAndOpensOthersDirectly() throws {
        let (confirmer, recorder) = make()
        confirmer.request(web)
        #expect(recorder.opened.isEmpty)
        #expect(confirmer.pendingURL == web)

        let mail = try #require(URL(string: "mailto:a@b.com"))
        confirmer.request(mail)
        #expect(recorder.opened == [mail])
    }

    @Test func performWithNothingPendingIsHarmless() {
        let (confirmer, recorder) = make()
        confirmer.perform(.open)
        #expect(recorder.opened.isEmpty)
    }
}
