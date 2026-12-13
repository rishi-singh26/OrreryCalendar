//
//  InAppNotificationOverlay.swift
//  Orrery
//
//  Created by Rishi Singh on 16/10/26.
//
//  Shows `InAppNotificationManager`'s queue above the app, so notifications stay visible
//  over `.sheet()`/popover content. A ZStack inside the host's view tree can't do that — a
//  sheet presents above the whole host hierarchy.
//  iOS (below) uses one overlay `UIWindow` per `UIWindowScene`, resolved from *this* view
//  (never "the first scene"), so several iPad scenes each get their own. macOS gives each
//  notification its own window: see the `MacToast` folder.
//

import SwiftUI

extension EnvironmentValues {
    /// Identifies the hosting window, for notifications that belong to the window that
    /// posted them. `nil` outside `inAppNotificationOverlay()`.
    @Entry var notificationWindowID: UUID?
}

extension View {
    /// Apply once, near the root of each window's content (the view given to `WindowGroup`),
    /// but not to notification windows.
    func inAppNotificationOverlay() -> some View {
        modifier(InAppNotificationOverlayModifier())
    }
}

#if os(iOS)
import SwiftUI
import UIKit

struct InAppNotificationOverlayModifier: ViewModifier {
    @State private var controller = OverlayWindowController()
    
    func body(content: Content) -> some View {
        content
            .environment(\.notificationWindowID, controller.windowID)
            .background(
                WindowSceneFinder { scene in
                    controller.scheduleAttach(to: scene)
                }
            )
    }
}

/// Resolves the `UIWindowScene` hosting this view once UIKit places it in a window.
private struct WindowSceneFinder: UIViewRepresentable {
    var onResolve: (UIWindowScene) -> Void
    
    func makeUIView(context: Context) -> FinderView {
        let view = FinderView()
        view.onResolve = onResolve
        return view
    }
    
    func updateUIView(_ uiView: FinderView, context: Context) {
        uiView.onResolve = onResolve
        if let scene = uiView.window?.windowScene {
            onResolve(scene)
        }
    }
    
    final class FinderView: UIView {
        var onResolve: ((UIWindowScene) -> Void)?
        
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let scene = window?.windowScene {
                onResolve?(scene)
            }
        }
    }
}

/// Internal rather than private so that attaching and closing can be tested.
@MainActor
final class OverlayWindowController {
    private var overlayWindow: PassthroughWindow?
    private weak var attachedScene: UIWindowScene?
    private var activateObserver: NSObjectProtocol?
    /// Identifies this scene's overlay in `InAppNotificationManager`, which routes each
    /// notification to a single window.
    let windowID = UUID()
    
    /// Bumped when the host goes away, to void attaches that are still pending.
    private var closeCount = 0
    
    /// Watches the most recently scheduled scene for closing. Separate from the observers
    /// set up on attaching, because the scene can close before that.
    private var closeObserver: NSObjectProtocol?
    private weak var closeObservedHost: UIWindowScene?
    
    /// Attaches on the next main-actor turn: callers are inside a view update or layout
    /// pass, where the manager changes made by attaching can't be published. Does nothing
    /// if the host closes in the meantime. The returned task lets tests await the attach.
    @discardableResult
    func scheduleAttach(to scene: UIWindowScene) -> Task<Void, Never> {
        observeClose(of: scene)
        let scheduledAt = closeCount
        return Task { @MainActor in
            guard scheduledAt == closeCount else { return }
            attach(to: scene)
        }
    }
    
    private func observeClose(of scene: UIWindowScene) {
        guard closeObservedHost !== scene || closeObserver == nil else { return }
        stopObservingClose()
        closeObservedHost = scene
        closeObserver = NotificationCenter.default.addObserver(
            forName: UIScene.didDisconnectNotification,
            object: scene,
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
    
    private func attach(to scene: UIWindowScene) {
        // Already attached to this scene (body re-evaluated): nothing to do.
        guard attachedScene !== scene || overlayWindow == nil else { return }
        detach()
        attachedScene = scene
        
        let manager = InAppNotificationManager.shared
        manager.registerWindow(windowID)
        if scene.activationState == .foregroundActive {
            manager.markWindowActive(windowID)
        }
        
        let window = PassthroughWindow(windowScene: scene)
        window.backgroundColor = .clear
        // Any touch in this scene reaches the overlay's hit test first, so it doubles as a
        // reliable "the user is working in this scene" signal (e.g. tapping between iPad
        // Split View / Stage Manager windows that are all foreground-active).
        let windowID = windowID
        window.onTouch = { manager.markWindowActive(windowID) }
        let hosting = UIHostingController(
            rootView: NotificationRoot(windowID: windowID)
                .environmentObject(InAppNotificationManager.shared)
        )
        hosting.view.backgroundColor = .clear
        window.rootViewController = hosting
        window.isHidden = false
        window.isUserInteractionEnabled = true
        overlayWindow = window
        
        activateObserver = NotificationCenter.default.addObserver(
            forName: UIScene.didActivateNotification,
            object: scene,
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
        if overlayWindow != nil {
            InAppNotificationManager.shared.unregisterWindow(windowID)
        }
        overlayWindow?.isHidden = true
        overlayWindow = nil
        attachedScene = nil
        if let activateObserver { NotificationCenter.default.removeObserver(activateObserver) }
        activateObserver = nil
    }
}

/// The overlay's content. On a device with a hinge (iPhone Duo) the notifications sit in the
/// first pane of a split arrangement, so they stay clear of the fold in every pose, like the
/// main layout. Elsewhere they fill the window.
private struct NotificationRoot: View {
    let windowID: UUID
    
    /// Latches on the first hinge report, as `PhoneRootView` does, so the content isn't
    /// swapped when the device opens or closes.
    @State private var hasHinge = false
    @State private var topInset: CGFloat = 0
    
    var body: some View {
        Group {
            if #available(iOS 27.1, *), hasHinge {
                ArrangementView {
                    NotificationContainer(windowID: windowID)
                        // Banners don't stretch across a wide pane, as in inner portrait. Wide
                        // enough to leave the outer display and inner landscape as they are.
                        .frame(maxWidth: 440)
                        .frame(maxWidth: .infinity)
                        // The outer display has no top inset, which would leave them
                        // flush with the edge of the screen.
                        .padding(.top, topInset == 0 ? 8 : 0)
                } secondary: {
                    Color.clear
                }
                .arrangementViewStyle(.split)
            } else {
                NotificationContainer(windowID: windowID)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { topInset = $0 }
        .modifier(HingeLatch(hasHinge: $hasHinge))
    }
}

private struct HingeLatch: ViewModifier {
    @Binding var hasHinge: Bool
    
    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.onHingeChange { _, context in
                if context.hinge != nil { hasHinge = true }
            }
        } else {
            content
        }
    }
}

/// Transparent, scene-filling window that only claims touches that land on notification content.
private final class PassthroughWindow: UIWindow {
    /// Called whenever a touch is hit-tested in this window's scene.
    var onTouch: (() -> Void)?
    
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if event?.type == .touches { onTouch?() }
        guard let hitView = super.hitTest(point, with: event),
              let rootView = rootViewController?.view else { return nil }
        
        if #available(iOS 26.0, *) {
            // On iOS 26 the SwiftUI hierarchy is opaque to UIKit: the hosting view no
            // longer exposes its content as hit-testable subviews, so the subview walk
            // below finds nothing. Decide pass-through from CALayer hit testing instead:
            // a hit on the hosting view's own layer means the touch landed on empty area.
            let hitLayer = rootView.layer.hitTest(point)
            return (hitLayer == nil || hitLayer === rootView.layer) ? nil : hitView
        } else {
            // iOS 18: check each subview in the overlay from front to back. A hit means
            // the touch landed on notification content, but return the hosting view
            // itself rather than the inner subview that was hit. Returning SwiftUI's
            // internal `_UIGraphicsView`/`CGDrawingView` routes the touch correctly but
            // SwiftUI never acts on it, leaving buttons and drag gestures dead on iOS 18.
            for subview in rootView.subviews.reversed() {
                let pointInSubview = subview.convert(point, from: rootView)
                if subview.hitTest(pointInSubview, with: event) != nil {
                    return rootView
                }
            }
            return nil
        }
    }
}
#endif
