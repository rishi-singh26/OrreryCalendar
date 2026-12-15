//
//  AppUpdateView.swift
//  Orrery
//
//  The "update available" sheet, shown at launch and from Settings.
//

import SwiftUI

struct AppUpdateView: View {
    let update: AppUpdate

    @Environment(\.dismiss) private var dismiss
    @State private var linkConfirmer = ExternalLinkConfirmer()
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The sheet can be presented from above the app's `ThemeReader`, so it applies the
    /// Appearance setting itself.
    @AppStorage(AppStorageKeys.appearanceMode) private var appearanceMode: AppearanceMode = .system

    var body: some View {
        bodyContent.confirmExternalLinks(linkConfirmer)
    }

    @ViewBuilder
    private var bodyContent: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 15) {
                    Image(systemName: "arrow.2.circlepath")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding()
                        .background(Color.accentColor.gradient, in: .rect(cornerRadius: 20))
                        .accessibilityHidden(true)

                    VStack(spacing: 8) {
                        Text("App Update Available")
                            .font(.title2.bold())
                            .accessibilityAddTraits(.isHeader)

                        Text("v\(update.currentVersion) → v\(update.availableVersion)")
                            .font(.callout.monospaced())
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("From version \(update.currentVersion) to \(update.availableVersion)")
                    }
                    .multilineTextAlignment(.center)

                    if let notes = update.releaseNotes, !notes.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("What's New")
                                .font(.headline)
                                .accessibilityAddTraits(.isHeader)
                            Text(notes)
                                .font(.callout)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 5)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                .padding(.top, 30)
                .padding(.bottom, 15)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 8) {
                AppButton(action: openStore) {
                    Text("Update App")
                        .fontWeight(.medium)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .prominentGlassButtonStyle()
                .keyboardShortcut(.defaultAction)

                AppButton(role: .cancel) {
                    dismiss()
                } label: {
                    Text("Not Now")
                        .fontWeight(.medium)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.borderless)
                .controlSize(.large)
                .keyboardShortcut(.cancelAction)
            }
            // The same inset as the app icon picker's button.
            .padding(.horizontal, 30)
            .padding(.vertical, 10)
        }
        .fontDesign(.rounded)
        .preferredColorScheme(appearanceMode.colorScheme)
#if os(macOS)
        .frame(width: 380, height: 460)
#else
        .presentationDetents(detents)
#endif
    }

#if os(iOS)
    private var detents: Set<PresentationDetent> {
        // Half height leaves no room to read at the accessibility text sizes.
        if dynamicTypeSize.isAccessibilitySize { return [.large] }
        // Not `.medium`, which on iPad and iPhone Duo is too short to show the release notes.
        return [.height(500), .large]
    }
#endif

    private func openStore() {
        linkConfirmer.request(update.storeURL)
    }
}

#Preview {
    AppUpdateView(update: AppUpdate(
        currentVersion: "2026.1",
        availableVersion: "2026.2",
        releaseNotes: "• Faster scrubbing.\n• A few fixes.",
        storeURL: URL(string: "https://apps.apple.com")!
    ))
}
