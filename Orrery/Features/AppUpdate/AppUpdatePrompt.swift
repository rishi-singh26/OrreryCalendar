//
//  AppUpdatePrompt.swift
//  Orrery
//
//  Runs the launch update check and shows its sheet in one window.
//

import SwiftUI

private struct AppUpdatePromptModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @State private var windowID = UUID()
    @State private var probe = WindowPresentationProbe()

    private var controller: AppUpdateController { .shared }

    private var presentedUpdate: Binding<AppUpdate?> {
        Binding(
            get: { controller.presenterID == windowID ? controller.pendingUpdate : nil },
            set: { newValue in
                if newValue == nil, let update = controller.pendingUpdate {
                    controller.dismiss(update)
                }
            }
        )
    }

    /// True while an update is waiting for a window and this one could take it. It turns
    /// true again for another window if the presenting one is closed. The Welcome or
    /// What's New sheet goes first.
    private var canClaim: Bool {
        scenePhase == .active && controller.pendingUpdate != nil && controller.presenterID == nil
            && OnboardingController.shared.pending == nil
    }
    
    func body(content: Content) -> some View {
        content
            .background(WindowPresentationProbeView(probe: probe))
            .task { controller.startAutomaticCheck() }
            .task(id: canClaim) {
                guard canClaim else { return }
                // Wait for whatever the user has open to close.
                while probe.isPresenting {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }
                }
                controller.claimPresentation(windowID)
            }
            .onDisappear { controller.releasePresentation(windowID) }
            .sheet(item: presentedUpdate) { update in
                AppUpdateView(update: update)
            }
    }
}

extension View {
    /// Apply once, near the root of each main window's content.
    func appUpdatePrompt() -> some View {
        modifier(AppUpdatePromptModifier())
    }
}
