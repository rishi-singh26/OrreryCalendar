//
//  MacNotificationHost.swift
//  Orrery
//
//  Created by Rishi Singh on 16/10/26.
//
//  The macOS side of `inAppNotificationOverlay()`. Notifications have windows of their own
//  (see `MacToastPresenter`), so nothing is drawn in the app's windows. Each still
//  registers with the manager, so that its action toasts go when it closes.
//

#if os(macOS)
import SwiftUI
import AppKit

struct InAppNotificationOverlayModifier: ViewModifier {
    @Environment(\.openWindow) private var openWindow
    @State private var controller = OverlayWindowController()
    
    func body(content: Content) -> some View {
        content
            .environment(\.notificationWindowID, controller.windowID)
            .background(
                WindowFinder { window in
                    controller.scheduleAttach(to: window)
                }
            )
            .onAppear { MacToastPresenter.shared.connect(openWindow) }
    }
}

/// Opens the main window on a click of the Dock icon when only notification windows are
/// open. AppKit counts those as open windows, so it wouldn't open one itself.
final class NotificationReopenDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        // Notification windows can't become main; every other window of the app can.
        guard hasVisibleWindows, !MacToastPresenter.shared.presented.isEmpty,
              !sender.windows.contains(where: { $0.isVisible && $0.canBecomeMain })
        else { return true }
        
        if let minimised = sender.windows.first(where: \.isMiniaturized) {
            minimised.deminiaturize(nil)
        } else {
            // SwiftUI's own delegate, which opens the main window.
            _ = sender.delegate?.applicationOpenUntitledFile?(sender)
        }
        return false
    }
}

/// Resolves the `NSWindow` hosting this view once AppKit places it in a window.
private struct WindowFinder: NSViewRepresentable {
    var onResolve: (NSWindow) -> Void
    
    func makeNSView(context: Context) -> FinderView {
        let view = FinderView()
        view.onResolve = onResolve
        return view
    }
    
    func updateNSView(_ nsView: FinderView, context: Context) {
        nsView.onResolve = onResolve
        if let window = nsView.window {
            onResolve(window)
        }
    }
    
    final class FinderView: NSView {
        var onResolve: ((NSWindow) -> Void)?
        
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window {
                onResolve?(window)
            }
        }
    }
}

/// Internal rather than private so that attaching and closing can be tested.
@MainActor
final class OverlayWindowController {
    private weak var hostWindow: NSWindow?
    private var keyObserver: NSObjectProtocol?
    /// Identifies this window in `InAppNotificationManager`, which routes each
    /// notification to a single window.
    let windowID = UUID()
    
    /// Bumped when the host goes away, to void attaches that are still pending.
    private var closeCount = 0
    
    /// Watches the most recently scheduled window for closing. Separate from the observers
    /// set up on attaching, because the window can close before that.
    private var closeObserver: NSObjectProtocol?
    private weak var closeObservedHost: NSWindow?
    
    /// Attaches on the next main-actor turn: callers are inside a view update or layout
    /// pass, where the manager changes made by attaching can't be published. Does nothing
    /// if the host closes in the meantime. The returned task lets tests await the attach.
    @discardableResult
    func scheduleAttach(to window: NSWindow) -> Task<Void, Never> {
        observeClose(of: window)
        let scheduledAt = closeCount
        return Task { @MainActor in
            guard scheduledAt == closeCount else { return }
            attach(to: window)
        }
    }
    
    private func observeClose(of window: NSWindow) {
        guard closeObservedHost !== window || closeObserver == nil else { return }
        stopObservingClose()
        closeObservedHost = window
        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.hostDidClose() }
        }
    }
    
    private func stopObservingClose() {
        if let closeObserver { NotificationCenter.default.removeObserver(closeObserver) }
        closeObserver = nil
        closeObservedHost = nil
    }
    
    private func hostDidClose() {
        closeCount += 1
        stopObservingClose()
        detach()
        // `detach` only unregisters an attached overlay. If this one never attached, a
        // toast may still be waiting for it.
        InAppNotificationManager.shared.unregisterWindow(windowID)
    }
    
    private func attach(to window: NSWindow) {
        // Already attached to this window (body re-evaluated): nothing to do.
        guard hostWindow !== window else { return }
        detach()
        hostWindow = window
        
        let manager = InAppNotificationManager.shared
        manager.registerWindow(windowID)
        if window.isKeyWindow {
            manager.markWindowActive(windowID)
        }
        MacToastPresenter.shared.setHost(window, for: windowID)
        
        keyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                InAppNotificationManager.shared.markWindowActive(self.windowID)
            }
        }
    }
    
    private func detach() {
        // The first attach detaches too; unregistering then would drop a toast that was
        // posted to this window before it registered.
        if hostWindow != nil {
            InAppNotificationManager.shared.unregisterWindow(windowID)
            MacToastPresenter.shared.setHost(nil, for: windowID)
        }
        hostWindow = nil
        if let keyObserver { NotificationCenter.default.removeObserver(keyObserver) }
        keyObserver = nil
    }
}
#endif
