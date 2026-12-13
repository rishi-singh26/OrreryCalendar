//
//  MacToastPresenter.swift
//  Orrery
//
//  Turns `InAppNotificationManager`'s queue into windows on macOS: opens one for each new
//  notification and closes it when the notification leaves the queue. The first opens in the
//  middle of the screen's lower half and each further one a step down and to the right of
//  the one in front, the newest on top. They can be dragged, and stay above other apps on every Space.
//
//  SwiftUI can set a scene's default position, but not from within a window, and it
//  cascades windows opened together. So the windows are moved with `setFrameOrigin`.
//

#if os(macOS)
import SwiftUI
import AppKit
import Combine

@MainActor
@Observable
final class MacToastPresenter {
    static let shared = MacToastPresenter()
    /// How far down and right of the one in front a new window opens.
    static let stagger: CGFloat = 24
    /// How long a notification takes to fade in or out.
    static let fadeDuration: TimeInterval = 0.25
    
    /// Notifications that have a window, newest first: their order from front to back.
    private(set) var presented: [UUID] = []
    
    @ObservationIgnored private var openWindow: OpenWindowAction?
    @ObservationIgnored private var windows: [UUID: NSWindow] = [:]
    /// Where each window was last put, to tell whether it has been dragged since.
    @ObservationIgnored private var placedFrames: [UUID: NSRect] = [:]
    /// The windows put in the starting position rather than beside another.
    @ObservationIgnored private var atStart: Set<UUID> = []
    @ObservationIgnored private var windowObservers: [UUID: [NSObjectProtocol]] = [:]
    /// The app windows that host notifications, by `notificationWindowID`.
    @ObservationIgnored private var hosts: [UUID: WeakWindow] = [:]
    /// The screen to put windows on, taken when the first of them opens.
    @ObservationIgnored private var screen: NSScreen?
    @ObservationIgnored private var subscriptions: Set<AnyCancellable> = []
    
    private var manager: InAppNotificationManager { .shared }
    
    private init() {
        manager.$notificationQueue
            // `@Published` publishes before the change is made, and often during a view
            // update, where a window can't be opened.
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.sync() } }
            .store(in: &subscriptions)
        
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.screensDidChange() } }
            .store(in: &subscriptions)
    }
    
    // MARK: - Hosts
    
    /// Keeps the means to open windows, which stays usable after the view it came from
    /// has gone.
    func connect(_ openWindow: OpenWindowAction) {
        self.openWindow = openWindow
        Task { @MainActor in sync() }
    }
    
    func setHost(_ window: NSWindow?, for windowID: UUID) {
        hosts[windowID] = window.map(WeakWindow.init)
    }
    
    // MARK: - Queue
    
    func isPresenting(_ id: UUID) -> Bool {
        presented.contains(id)
    }
    
    /// The window showing the notification with `id`, once it has one.
    func window(for id: UUID) -> NSWindow? {
        windows[id]
    }
    
    /// Whether the mouse button is down on the notification's window, as while dragging it.
    func isHeld(_ id: UUID) -> Bool {
        guard let window = windows[id], NSEvent.pressedMouseButtons & 1 != 0 else { return false }
        return window.frame.contains(NSEvent.mouseLocation)
    }
    
    private func sync() {
        let queue = manager.notificationQueue
        let queued = Set(queue.map(\.id))
        let gone = presented.filter { !queued.contains($0) }
        if !gone.isEmpty {
            presented.removeAll { gone.contains($0) }
            // The shadow isn't part of the view, so the window fades to take it along.
            NSAnimationContext.runAnimationGroup { context in
                context.duration = Self.fadeDuration
                gone.forEach { windows[$0]?.animator().alphaValue = 0 }
            }
            // Each view sees this, fades out and dismisses its window.
            gone.forEach(forgetWindow)
        }
        
        if let openWindow {
            for notification in queue where !presented.contains(notification.id) {
                if presented.isEmpty { screen = NSApp.keyWindow?.screen ?? NSScreen.main }
                presented.insert(notification.id, at: 0)
                openWindow(id: ToastWindow.id, value: MacToast(notification))
            }
        }
    }
    
    /// Runs the notification's action for the window that posted it, then removes it.
    func performAction(of id: UUID) {
        guard let notification = manager.notificationQueue.first(where: { $0.id == id }),
              let action = notification.action else { return }
        // The action opens something for that window, which may be behind another.
        if let host = notification.windowID.flatMap({ hosts[$0]?.window }) {
            NSApp.activate()
            host.makeKeyAndOrderFront(nil)
        }
        action.perform()
        manager.removeNotification(id)
    }
    
    // MARK: - Windows
    
    func windowResolved(_ window: NSWindow, for id: UUID) {
        guard isPresenting(id), windows[id] !== window else { return }
        forgetWindow(id)
        
        // The system's shadow also outlines the card, as on other floating panels.
        window.hasShadow = true
        window.isExcludedFromWindowsMenu = true
        // Stays in view over other apps and on whichever Space is showing.
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        
        let center = NotificationCenter.default
        windowObservers[id] = [
            center.addObserver(forName: NSWindow.didResizeNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.windowDidResize(id) }
            },
            // Closed by something other than the queue.
            center.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.manager.removeNotification(id) }
            },
        ]
        windows[id] = window
        place(window, for: id)
        // Invisible until now: see `WindowReader`.
        window.alphaValue = 1
        restack()
    }
    
    private func forgetWindow(_ id: UUID) {
        windowObservers.removeValue(forKey: id)?.forEach { NotificationCenter.default.removeObserver($0) }
        windows[id] = nil
        placedFrames[id] = nil
        atStart.remove(id)
    }
    
    /// Keeps the newest in front, whatever order the windows arrived in. "Regardless", as
    /// Orrery may not be the active app.
    private func restack() {
        for id in presented.reversed() {
            windows[id]?.orderFrontRegardless()
        }
    }
    
    // MARK: - Placement
    
    /// The frontmost of the windows already in place.
    private var frontWindow: NSWindow? {
        let inPlace = placedFrames.keys.compactMap { windows[$0] }
        let numbers = NSWindow.windowNumbers(options: []) ?? []
        return numbers.lazy.compactMap { number in inPlace.first { $0.windowNumber == number.intValue } }.first
    }
    
    /// Puts a new window in the starting position or, with others open, a step down and to
    /// the right of the one in front, wherever that has been dragged to.
    private func place(_ window: NSWindow, for id: UUID) {
        guard let front = frontWindow, let area = (front.screen ?? NSScreen.main)?.visibleFrame else {
            moveToStart(window, for: id)
            return
        }
        var topLeft = NSPoint(x: front.frame.minX, y: front.frame.maxY)
        // Another step for each window already there, so that none is hidden exactly.
        for _ in 0...placedFrames.count {
            topLeft.x += Self.stagger
            topLeft.y -= Self.stagger
            // Back to the screen's near edge rather than past the far one.
            if topLeft.x + window.frame.width > area.maxX { topLeft.x = area.minX }
            if topLeft.y - window.frame.height < area.minY { topLeft.y = area.maxY }
            if !placedFrames.values.contains(where: { $0.minX == topLeft.x && $0.maxY == topLeft.y }) { break }
        }
        window.setFrameTopLeftPoint(topLeft)
        placedFrames[id] = window.frame
    }
    
    /// Centred across the screen, and in the middle of its lower half.
    private func moveToStart(_ window: NSWindow, for id: UUID) {
        let screen = screen.flatMap { NSScreen.screens.contains($0) ? $0 : nil } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        window.setFrameOrigin(NSPoint(x: (area.midX - window.frame.width / 2).rounded(),
                                      // A tall one stays above the bottom edge.
                                      y: max((area.minY + area.height / 4 - window.frame.height / 2).rounded(), area.minY)))
        atStart.insert(id)
        placedFrames[id] = window.frame
    }
    
    /// The shadow follows the shape of what the window drew when it was last worked out,
    /// so it has to be asked for again once that changes.
    func updateShadow(for id: UUID) {
        windows[id]?.invalidateShadow()
    }
    
    /// Keeps a window where it was put when its content changes its size.
    private func windowDidResize(_ id: UUID) {
        guard let window = windows[id], let placed = placedFrames[id] else { return }
        updateShadow(for: id)
        if atStart.contains(id) {
            moveToStart(window, for: id)
        } else {
            window.setFrameTopLeftPoint(NSPoint(x: placed.minX, y: placed.maxY))
            placedFrames[id] = window.frame
        }
    }
    
    /// Brings back any window left off screen, and moves those still in the starting
    /// position to where that now is.
    private func screensDidChange() {
        for (id, window) in windows {
            let isOffScreen = !NSScreen.screens.contains { $0.visibleFrame.intersects(window.frame) }
            let isUnmovedAtStart = atStart.contains(id) && window.frame.origin == placedFrames[id]?.origin
            if isOffScreen || isUnmovedAtStart {
                moveToStart(window, for: id)
            }
        }
    }
    
    private struct WeakWindow {
        weak var window: NSWindow?
    }
}
#endif
