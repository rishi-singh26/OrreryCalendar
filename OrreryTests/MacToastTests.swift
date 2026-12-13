//
//  MacToastTests.swift
//  OrreryTests
//
//  The notification windows on macOS.
//

#if os(macOS)
import Testing
import AppKit
@testable import Orrery

/// Serialized because the windows are shared by the whole app.
@MainActor
@Suite(.serialized)
struct MacToastTests {
    private var manager: InAppNotificationManager { .shared }
    private var presenter: MacToastPresenter { .shared }
    
    private func wait(until condition: () -> Bool) async throws {
        for _ in 0..<100 where !condition() {
            try await Task.sleep(for: .milliseconds(50))
        }
        try #require(condition())
    }
    
    /// Every toast window the app has open, whether or not the presenter knows of it.
    private var toastWindows: [NSWindow] {
        NSApp.windows.filter { $0.isVisible && $0.identifier?.rawValue.hasPrefix(ToastWindow.id) == true }
    }
    
    private func clear() async throws {
        manager.clearAllNotifications()
        try await wait { presenter.presented.isEmpty && toastWindows.isEmpty }
    }
    
    /// Waits for the windows of `ids` to open and for their slide into place to finish.
    private func windows(for ids: [UUID]) async throws -> [NSWindow] {
        try await wait { ids.allSatisfy { presenter.window(for: $0) != nil } }
        try await Task.sleep(for: .seconds(1))
        return ids.compactMap { presenter.window(for: $0) }
    }
    
    private func isAtStart(_ window: NSWindow) -> Bool {
        guard let area = window.screen?.visibleFrame else { return false }
        return abs(window.frame.midX - area.midX) <= 1 && abs(window.frame.midY - (area.minY + area.height / 4)) <= 1
    }
    
    @Test func aPostOpensOneWindowAndRemovingItClosesIt() async throws {
        try await clear()
        let keyWindow = NSApp.keyWindow
        
        let id = manager.showNotification(title: "One", message: "Message", type: .success)
        let window = try #require(try await windows(for: [id]).first)
        #expect(toastWindows == [window])
        #expect(!window.canBecomeKey)
        #expect(NSApp.keyWindow === keyWindow)
        #expect(window.isExcludedFromWindowsMenu)
        
        #expect(isAtStart(window))
        #expect(window.hasShadow)
        // Stays in view when Orrery isn't the active app, on every Space.
        #expect(window.alphaValue == 1 && !window.hidesOnDeactivate && window.level.rawValue > NSWindow.Level.normal.rawValue)
        #expect(window.collectionBehavior.contains(.canJoinAllSpaces))
        
        manager.removeNotification(id)
        try await wait { toastWindows.isEmpty }
        #expect(presenter.window(for: id) == nil)
    }
    
    @Test func longTextWrapsInsteadOfWidening() async throws {
        try await clear()
        let long = String(repeating: "a long message that has to wrap ", count: 12)
        let ids = [
            manager.showNotification(message: "short"),
            manager.showNotification(title: "Long", message: long),
        ]
        let result = try await windows(for: ids)
        // A 200 by 186 card inside the 10 points left for its shadow.
        #expect(result[0].frame.size == NSSize(width: 220, height: 206))
        #expect(result[1].frame.width <= 420)
        #expect(result[1].frame.height > result[0].frame.height)
        try await clear()
    }
    
    /// Whether `window` is one step down and to the right of `other`.
    private func isStaggered(_ window: NSWindow, from other: NSWindow) -> Bool {
        abs(window.frame.minX - other.frame.minX - MacToastPresenter.stagger) <= 1
            && abs(other.frame.maxY - window.frame.maxY - MacToastPresenter.stagger) <= 1
    }
    
    @Test func windowsAreStaggeredFromTheStartNewestInFront() async throws {
        try await clear()
        let first = manager.showNotification(title: "First")
        let oldest = try #require(try await windows(for: [first]).first)
        #expect(isAtStart(oldest))
        let second = manager.showNotification(title: "Second", message: "Taller")
        let middle = try #require(try await windows(for: [second]).first)
        let third = manager.showActionToast(title: "Third", systemImage: "gear", actionTitle: "Go", in: nil) {}
        let newest = try #require(try await windows(for: [third]).first)
        
        #expect(isStaggered(middle, from: oldest))
        #expect(isStaggered(newest, from: middle))
        #expect(NSApp.orderedWindows.filter(toastWindows.contains) == [newest, middle, oldest])
        
        // The others stay where they are.
        let frames = [oldest.frame, newest.frame]
        manager.removeNotification(second)
        try await wait { toastWindows.count == 2 }
        #expect([oldest.frame, newest.frame] == frames)
        
        // With none left, the next is back at the start.
        try await clear()
        let later = manager.showNotification(title: "Later")
        #expect(isAtStart(try #require(try await windows(for: [later]).first)))
        try await clear()
    }
    
    @Test func notificationsPostedTogetherDoNotCoverOneAnother() async throws {
        try await clear()
        let ids = (1...4).map { manager.showNotification(title: "Number \($0)") }
        let all = try await windows(for: ids)
        #expect(Set(all.map { "\($0.frame.minX) \($0.frame.maxY)" }).count == 4)
        #expect(all.filter(isAtStart).count == 1)
        try await clear()
    }
    
    /// Moving the window stands in for a drag, which needs a real mouse.
    @Test func aNewWindowFollowsOneThatWasDragged() async throws {
        try await clear()
        let id = manager.showNotification(title: "Dragged")
        let window = try #require(try await windows(for: [id]).first)
        
        let origin = NSPoint(x: window.frame.minX - 150, y: window.frame.minY + 80)
        window.setFrameOrigin(origin)
        
        let later = manager.showNotification(title: "Later")
        let newcomer = try #require(try await windows(for: [later]).first)
        #expect(window.frame.origin == origin)
        #expect(isStaggered(newcomer, from: window))
        try await clear()
    }
    
    /// Toasts have no design of their own on macOS.
    @Test func aToastLooksLikeANotification() async throws {
        try await clear()
        manager.showToast(title: "Same text", type: .success, timing: .tenSeconds)
        let toast = try #require(manager.notificationQueue.last).id
        let notification = manager.showNotification(title: "Same text", type: .success, timing: .tenSeconds, autoDismiss: true)
        let pair = try await windows(for: [toast, notification])
        #expect(pair[0].frame.size == pair[1].frame.size)
        try await clear()
    }
    
    @Test func aToastDismissesItself() async throws {
        try await clear()
        manager.showToast(title: "Brief", timing: .short)
        try await wait { toastWindows.count == 1 }
        try await wait { toastWindows.isEmpty && manager.notificationQueue.isEmpty }
    }
    
    @Test func theActionRunsOnceAndRemovesTheToast() async throws {
        try await clear()
        var runs = 0
        let id = manager.showActionToast(title: "T", systemImage: "gear", actionTitle: "A", in: nil) { runs += 1 }
        _ = try await windows(for: [id])
        
        presenter.performAction(of: id)
        presenter.performAction(of: id)
        #expect(runs == 1)
        try await wait { toastWindows.isEmpty }
    }
    
    private func click(_ window: NSWindow, at point: NSPoint) async throws {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            NSApp.postEvent(event, atStart: false)
            try await Task.sleep(for: .milliseconds(200))
        }
    }
    
    /// The close button's middle is 34 in from the top right corner: 10 of window padding,
    /// 10 to the button, then half of it.
    private func clickCloseButton(of window: NSWindow) async throws {
        try await click(window, at: NSPoint(x: window.frame.width - 34, y: window.frame.height - 34))
    }
    
    @Test func theCloseButtonRemovesOneThatStays() async throws {
        try await clear()
        let id = manager.showNotification(title: "Title")
        let window = try #require(try await windows(for: [id]).first)
        try await clickCloseButton(of: window)
        try await wait { manager.notificationQueue.isEmpty && toastWindows.isEmpty }
    }
    
    @Test func oneThatClosesByItselfHasNoCloseButton() async throws {
        try await clear()
        let id = manager.showNotification(title: "Title", timing: .tenSeconds, autoDismiss: true)
        let window = try #require(try await windows(for: [id]).first)
        try await clickCloseButton(of: window)
        try await Task.sleep(for: .milliseconds(500))
        #expect(manager.notificationQueue.map(\.id) == [id])
        try await clear()
    }
    
    /// The action fills the width, 42 above the window's bottom: 10 of window padding, 16 of
    /// card padding, then half a button.
    @Test(arguments: [0.05, 0.5, 0.95])
    func theActionFillsTheWidth(fraction: CGFloat) async throws {
        try await clear()
        var runs = 0
        let id = manager.showActionToast(title: "Title", systemImage: "gear", actionTitle: "Action", in: nil) { runs += 1 }
        let window = try #require(try await windows(for: [id]).first)
        try await click(window, at: NSPoint(x: 34 + (window.frame.width - 68) * fraction, y: 42))
        try await wait { runs == 1 && toastWindows.isEmpty }
    }
    
    @Test func closingAnActionToastDoesNotRunItsAction() async throws {
        try await clear()
        var runs = 0
        let id = manager.showActionToast(title: "Title", systemImage: "gear", actionTitle: "Action", in: nil) { runs += 1 }
        let window = try #require(try await windows(for: [id]).first)
        try await clickCloseButton(of: window)
        try await wait { manager.notificationQueue.isEmpty && toastWindows.isEmpty }
        #expect(runs == 0)
    }
    
    @Test func closingTheWindowRemovesTheNotification() async throws {
        try await clear()
        let id = manager.showNotification(title: "Closed from outside")
        let window = try #require(try await windows(for: [id]).first)
        window.close()
        try await wait { !manager.notificationQueue.contains { $0.id == id } && presenter.presented.isEmpty }
    }
    
    @Test func removingBeforeTheWindowAppearsLeavesNoWindow() async throws {
        try await clear()
        let id = manager.showNotification(title: "Gone at once")
        try await wait { presenter.isPresenting(id) }
        manager.removeNotification(id)
        try await Task.sleep(for: .seconds(1.5))
        #expect(toastWindows.isEmpty)
    }
}
#endif
