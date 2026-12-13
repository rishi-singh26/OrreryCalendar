//
//  InAppNotificationOverlayTests.swift
//  OrreryTests
//
//  When a window registers for notifications, and what happens when its host closes.
//

import Testing
import Foundation
#if os(iOS)
import UIKit
#else
import AppKit
#endif
@testable import Orrery

/// The window or scene an overlay attaches to.
@MainActor
private struct Host {
#if os(iOS)
    /// The test app's own scene: another one can't be created from a test.
    let scene: UIWindowScene
    
    init() throws {
        scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    }
    
    func scheduleAttach(_ controller: OverlayWindowController) -> Task<Void, Never> {
        controller.scheduleAttach(to: scene)
    }
    
    /// Posts what the system posts when the scene goes away; the scene itself stays.
    func close() {
        NotificationCenter.default.post(name: UIScene.didDisconnectNotification, object: scene)
    }
#else
    let window: NSWindow
    
    init() throws {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
                          styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
    }
    
    func scheduleAttach(_ controller: OverlayWindowController) -> Task<Void, Never> {
        controller.scheduleAttach(to: window)
    }
    
    func close() {
        window.close()
    }
#endif
}

/// Serialized because on iOS every test shares one scene, so closing it affects them all.
@MainActor
@Suite(.serialized)
struct InAppNotificationOverlayTests {
    private var manager: InAppNotificationManager { .shared }
    
    /// Registration is private to the manager, but only a registered window can become the
    /// target of new notifications.
    private func isRegistered(_ windowID: UUID) -> Bool {
        manager.markWindowActive(windowID)
        manager.showToast(title: "Probe")
        guard let probe = manager.notificationQueue.last else { return false }
        manager.removeNotification(probe.id)
        return probe.windowID == windowID
    }
    
    private func postActionToast(in windowID: UUID) -> UUID {
        manager.showActionToast(title: "T", systemImage: "gear", actionTitle: "A", in: windowID) {}
    }
    
    private func notification(_ id: UUID) -> InAppNotification? {
        manager.notificationQueue.first { $0.id == id }
    }
    
    @Test func attachWaitsForTheNextTurn() async throws {
        let host = try Host()
        let controller = OverlayWindowController()
        defer { host.close() }
        
        let attach = host.scheduleAttach(controller)
        #expect(!isRegistered(controller.windowID))
        await attach.value
        #expect(isRegistered(controller.windowID))
    }
    
    @Test func toastPostedBeforeTheFirstAttachSurvivesIt() async throws {
        let host = try Host()
        let controller = OverlayWindowController()
        defer { host.close() }
        
        let toast = postActionToast(in: controller.windowID)
        defer { manager.removeNotification(toast) }
        await host.scheduleAttach(controller).value
        
        #expect(notification(toast)?.windowID == controller.windowID)
    }
    
    @Test func attachingAgainToTheSameHostChangesNothing() async throws {
        let host = try Host()
        let controller = OverlayWindowController()
        defer { host.close() }
        
        await host.scheduleAttach(controller).value
        let toast = postActionToast(in: controller.windowID)
        defer { manager.removeNotification(toast) }
        await host.scheduleAttach(controller).value
        
        // Detaching and reattaching would have dropped the toast.
        #expect(notification(toast) != nil)
    }
    
    @Test func closingTheHostDetachesTheOverlay() async throws {
        let host = try Host()
        let controller = OverlayWindowController()
        
        await host.scheduleAttach(controller).value
        manager.markWindowActive(controller.windowID)
        manager.showNotification(title: "Plain")
        let plain = try #require(manager.notificationQueue.last).id
        defer { manager.removeNotification(plain) }
        let toast = postActionToast(in: controller.windowID)
        defer { manager.removeNotification(toast) }
        
        host.close()
        
        #expect(!isRegistered(controller.windowID))
        // The action toast goes with its window; other notifications are kept and moved.
        #expect(notification(toast) == nil)
        let kept = try #require(notification(plain))
        #expect(kept.windowID != controller.windowID)
    }
    
    @Test func closingTheHostCancelsAPendingAttach() async throws {
        let host = try Host()
        let controller = OverlayWindowController()
        defer { host.close() }
        await host.scheduleAttach(controller).value
        
        // A view update schedules another attach, and the host closes before it runs.
        let pending = host.scheduleAttach(controller)
        host.close()
        await pending.value
        
        #expect(!isRegistered(controller.windowID))
    }
    
    @Test func closingTheHostBeforeTheFirstAttachCancelsIt() async throws {
        let host = try Host()
        let controller = OverlayWindowController()
        defer { host.close() }
        
        let toast = postActionToast(in: controller.windowID)
        defer { manager.removeNotification(toast) }
        let pending = host.scheduleAttach(controller)
        host.close()
        await pending.value
        
        #expect(!isRegistered(controller.windowID))
        // It was waiting for a window that is now gone.
        #expect(notification(toast) == nil)
    }
    
#if os(macOS)
    @Test func closingThePreviousWindowKeepsThePendingMoveToANewOne() async throws {
        let old = try Host()
        let new = try Host()
        let controller = OverlayWindowController()
        defer { new.close() }
        await old.scheduleAttach(controller).value
        
        let pending = new.scheduleAttach(controller)
        old.close()
        await pending.value
        
        #expect(isRegistered(controller.windowID))
    }
#endif
    
    @Test func overlayAttachesAgainAfterTheHostReopens() async throws {
        let host = try Host()
        let controller = OverlayWindowController()
        defer { host.close() }
        
        await host.scheduleAttach(controller).value
        host.close()
        await host.scheduleAttach(controller).value
        
        #expect(isRegistered(controller.windowID))
    }
}
