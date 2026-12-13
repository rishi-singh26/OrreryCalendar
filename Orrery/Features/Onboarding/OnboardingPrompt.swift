//
//  OnboardingPrompt.swift
//  Orrery
//
//  Shows the Welcome or What's New sheet in one window.
//

import SwiftUI

private struct OnboardingPromptModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @State private var windowID = UUID()
    @State private var probe = WindowPresentationProbe()

    private var controller: OnboardingController { .shared }

    private var presented: Binding<OnboardingKind?> {
        Binding(
            get: { controller.presenterID == windowID ? controller.pending : nil },
            // Closed some other way than Continue: it's still due.
            set: { if $0 == nil { controller.releasePresentation(windowID) } }
        )
    }

    /// True while the sheet is waiting for a window and this one could take it.
    private var canClaim: Bool {
        scenePhase == .active && controller.pending != nil && controller.presenterID == nil
    }

    func body(content: Content) -> some View {
        content
            .background(WindowPresentationProbeView(probe: probe))
            .task(id: canClaim) {
                guard canClaim else { return }
                // Wait for whatever the user has open to close.
                while probe.isPresenting {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }
                }
                controller.claimPresentation(windowID)
            }
            .onDisappear { controller.releasePresentation(windowID) }
            .sheet(item: presented) { kind in
                OnboardingView(
                    kind: kind,
                    cards: OnboardingContent.cards(for: kind, version: controller.currentVersion),
                    onContinue: controller.finish
                )
            }
    }
}

extension View {
    /// Apply once, near the root of each main window's content.
    func onboardingPrompt() -> some View {
        modifier(OnboardingPromptModifier())
    }
}
