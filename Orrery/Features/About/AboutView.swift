//
//  AboutView.swift
//  Orrery
//
//  App information and links, opened from Settings: a sheet on iOS and iPadOS, its own
//  window on macOS, where the app menu's About item opens it too.
//

import StoreKit
import SwiftUI

struct AboutView: View {
#if os(macOS)
    static let windowID = "about"
#endif

    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @Environment(\.dismiss) private var dismiss
#if os(macOS)
    @Environment(\.openWindow) private var openWindow
#else
    @State private var showAcknowledgements = false
#endif
    /// The sheet or window is outside the app's `ThemeReader`, so it applies the
    /// Appearance setting itself.
    @AppStorage(AppStorageKeys.appearanceMode) private var appearanceMode: AppearanceMode = .system

    private static let appStoreID = "6808097388"
    private static let reviewURL = URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")!
    private static let feedbackURL = URL(string: "https://letterbird.co/orrery")!
    private static let privacyPolicyURL = URL(string: "https://orrery.rishisingh.in/privacy-policy.html")!
    private static let termsOfServiceURL = URL(string: "https://orrery.rishisingh.in/terms-of-service.html")!
    static let sourceCodeURL = URL(string: "https://github.com/rishi-singh26/OrreryCalendar-SwiftUI")!
    static let licenseURL = URL(string: "https://github.com/rishi-singh26/OrreryCalendar-SwiftUI/blob/main/LICENSE")!
    private static let websiteURL = URL(string: "https://orrery.rishisingh.in")!

    var body: some View {
#if os(macOS)
        content
            .frame(minWidth: 380, idealWidth: 380, minHeight: 460, idealHeight: 620)
            // The window has no Close button, so Esc needs its own.
            .background {
                Button("Close") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .opacity(0)
                    .accessibilityHidden(true)
            }
#else
        NavigationStack {
            content
                .navigationTitle("About")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        AppButton("Close", systemImage: "xmark", role: .cancel) {
                            dismiss()
                        }
                    }
                }
        }
        .sheet(isPresented: $showAcknowledgements) {
            AcknowledgementsView()
        }
#endif
    }

    private var content: some View {
        Form {
            Section {
                HStack(spacing: 15) {
                    Image(AboutView.iconName)
                        .resizable()
                        .frame(width: 70, height: 70)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading) {
                        Text("Orrery")
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text("v\(AppUpdateController.shared.currentVersion ?? "unknown")")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                linkRow("Help & Feedback", systemImage: "text.bubble", url: Self.feedbackURL)
                row("Rate Us", systemImage: "star") {
                    requestReview()
                }
                linkRow("Write Review on App Store", systemImage: "quote.bubble", url: Self.reviewURL)
            }

            Section {
                row("Acknowledgements", systemImage: "heart.text.square") {
#if os(macOS)
                    openWindow(id: AcknowledgementsView.windowID)
#else
                    showAcknowledgements = true
#endif
                }
                linkRow("Privacy Policy", systemImage: "lock.shield", url: Self.privacyPolicyURL)
                linkRow("Terms of Service", systemImage: "list.bullet.rectangle.portrait", url: Self.termsOfServiceURL)
            }

            Section {
                linkRow("Source Code - GitHub", systemImage: "chevron.left.forwardslash.chevron.right", url: Self.sourceCodeURL)
                linkRow("MIT License", systemImage: "checkmark.seal.text.page", url: Self.licenseURL)
            }

            Section {
                linkRow("orrery.rishisingh.in", systemImage: "network", url: Self.websiteURL)
                Text("Orrery is lovingly developed in India. 🇮🇳")
                    .font(.caption)
            }
        }
        .formStyle(.grouped)
        .tint(.accentColor)
        .fontDesign(.rounded)
        .preferredColorScheme(appearanceMode.colorScheme)
    }

    /// The primary app icon's flat preview image.
    private static let iconName = "Primary"

    private func linkRow(_ title: String, systemImage: String, url: URL) -> some View {
        row(title, systemImage: systemImage, opensLink: true) {
            open(url)
        }
    }

    private func row(
        _ title: String,
        systemImage: String,
        opensLink: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        AppButton(action: action) {
            HStack {
                Label(title, systemImage: systemImage)
                Spacer()
                if opensLink {
                    Image(systemName: "arrow.up.right")
                        .font(.footnote.bold())
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
#if os(macOS)
        // `.link` always draws in the system link color, ignoring the app's accent.
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
        .pointerStyle(.link)
#endif
    }

    private func open(_ url: URL) {
        openURL(url) { accepted in
            if !accepted {
                InAppNotificationManager.shared.showToast(
                    title: "Couldn't open the link.",
                    type: .error
                )
            }
        }
    }
}

#Preview {
    AboutView()
}
