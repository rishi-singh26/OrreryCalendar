//
//  MacToastPresenter.swift
//  Orrery
//
//  Turns `InAppNotificationManager`'s queue into windows on macOS: opens one for each new
//  notification and closes it when the notification leaves the queue. The windows all open
//  in the centre of the screen, over one another, the newest on top, and can be dragged.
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
    
    /// Notifications that have a window, newest first: their order from front to back.
    private(set) var presented: [UUID] = []
    
    @ObservationIgnored private var openWindow: OpenWindowAction?
    @ObservationIgnored private var windows: [UUID: NSWindow] = [:]
    /// Where each window was last put, to tell whether it has been dragged since.
    @ObservationIgnored private var placedFrames: [UUID: NSRect] = [:]
    @ObservationIgnored private var windowObservers: [UUID: [NSObjectProtocol]] = [:]
    /// The app windows that host notifications, by `notificationWindowID`.
    @ObservationIgnored private var hosts: [UUID: WeakWindow] = [:]
    /// The screen the windows now open are on.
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
        
        let center = NotificationCenter.default
        // Floating windows would otherwise sit over other apps. `hidesOnDeactivate` can't
        // be used: it doesn't hide a window opened while the app is already inactive.
        for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] {
            center.publisher(for: name)
                .sink { [weak self] _ in MainActor.assumeIsolated { self?.updateVisibility() } }
                .store(in: &subscriptions)
        }
        center.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.layout() } }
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
        layout()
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
        
        window.hasShadow = false
        window.isExcludedFromWindowsMenu = true
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle]
        
        let center = NotificationCenter.default
        windowObservers[id] = [
            center.addObserver(forName: NSWindow.didResizeNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.layout() }
            },
            // Closed by something other than the queue.
            center.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.manager.removeNotification(id) }
            },
        ]
        windows[id] = window
        layout()
        updateVisibility()
        restack()
    }
    
    private func forgetWindow(_ id: UUID) {
        windowObservers.removeValue(forKey: id)?.forEach { NotificationCenter.default.removeObserver($0) }
        windows[id] = nil
        placedFrames[id] = nil
    }
    
    /// Keeps the newest in front, whatever order the windows arrived in.
    private func restack() {
        for id in presented.reversed() {
            windows[id]?.orderFront(nil)
        }
    }
    
    private func updateVisibility() {
        for window in windows.values {
            window.alphaValue = NSApp.isActive ? 1 : 0
            window.ignoresMouseEvents = !NSApp.isActive
        }
    }
    
    /// Centres the windows on the screen, leaving any that have been dragged away.
    private func layout() {
        let screen = screen.flatMap { NSScreen.screens.contains($0) ? $0 : nil } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        for (id, window) in windows {
            let frame = window.frame
            // Moved without changing size since it was placed: by the user.
            if let placed = placedFrames[id], frame.size == placed.size, frame.origin != placed.origin {
                continue
            }
            window.setFrameOrigin(NSPoint(x: (area.midX - frame.width / 2).rounded(),
                                          y: (area.midY - frame.height / 2).rounded()))
            placedFrames[id] = window.frame
        }
    }
    
    private struct WeakWindow {
        weak var window: NSWindow?
    }
}
#endif
