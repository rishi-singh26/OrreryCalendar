//
//  ExternalLinkConfirmation.swift
//  Orrery
//
//  Asks before an external link opens in the browser. Every link, whether a markdown
//  link in a `Text` or a call to `openURL`, goes through the `openURL` environment, so
//  intercepting it there covers the whole app.
//

import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

nonisolated enum ExternalLinkPolicy {
    enum Button: Hashable {
        case copy, open, cancel

        var title: LocalizedStringKey {
            switch self {
            case .copy: "Copy"
            case .open: "Open"
            case .cancel: "Cancel"
            }
        }
    }

    /// The order of the alert's buttons.
    static let buttonOrder: [Button] = [.copy, .open, .cancel]

    /// Only web links need confirming; `mailto:` and the like are left to the system.
    static func requiresConfirmation(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            return false
        }
        return url.host(percentEncoded: false)?.isEmpty == false
    }

    static func clipboardString(for url: URL) -> String {
        url.absoluteString
    }
}

/// The side effects of the alert's buttons, injectable so tests can observe them.
struct ExternalLinkActions {
    var copy: (URL) -> Void
    var open: (URL) -> Void

    static let live = ExternalLinkActions(
        copy: { url in
            let string = ExternalLinkPolicy.clipboardString(for: url)
#if os(macOS)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(string, forType: .string)
#else
            UIPasteboard.general.string = string
#endif
        },
        open: { url in
#if os(macOS)
            NSWorkspace.shared.open(url)
#else
            UIApplication.shared.open(url)
#endif
        }
    )
}

@Observable
@MainActor
final class ExternalLinkConfirmer {
    private(set) var pendingURL: URL?
    private let actions: ExternalLinkActions

    init(actions: ExternalLinkActions? = nil) {
        self.actions = actions ?? .live
    }

    /// Returns `true` when the link is held back for confirmation.
    func intercept(_ url: URL) -> Bool {
        guard ExternalLinkPolicy.requiresConfirmation(url) else { return false }
        pendingURL = url
        return true
    }

    /// Opens `url` for a button in the app: after confirming a web link, straight away
    /// for anything else.
    func request(_ url: URL) {
        if !intercept(url) { actions.open(url) }
    }

    func perform(_ button: ExternalLinkPolicy.Button) {
        defer { pendingURL = nil }
        guard let url = pendingURL else { return }
        switch button {
        case .copy: actions.copy(url)
        case .open: actions.open(url)
        case .cancel: break
        }
    }

    func dismiss() {
        pendingURL = nil
    }
}

private struct ExternalLinkConfirmation: ViewModifier {
    @State private var ownConfirmer = ExternalLinkConfirmer()
    let provided: ExternalLinkConfirmer?

    private var confirmer: ExternalLinkConfirmer { provided ?? ownConfirmer }

    func body(content: Content) -> some View {
        content
            .environment(\.openURL, OpenURLAction { url in
                MainActor.assumeIsolated { confirmer.intercept(url) } ? .handled : .systemAction
            })
            .alert(
                "Open this link?",
                isPresented: Binding(
                    get: { confirmer.pendingURL != nil },
                    set: { if !$0 { confirmer.dismiss() } }
                ),
                presenting: confirmer.pendingURL
            ) { _ in
                ForEach(ExternalLinkPolicy.buttonOrder, id: \.self) { button in
                    Button(button.title, role: button == .cancel ? .cancel : nil) {
                        confirmer.perform(button)
                    }
                }
            } message: { url in
                Text(url.absoluteString)
            }
    }
}

extension View {
    /// Asks for confirmation before any external link opens in the browser. Apply it at
    /// the root of the app and of every sheet or window: an alert attached beneath a
    /// presented sheet doesn't show.
    ///
    /// A view that opens links itself, rather than through a `Link` or markdown, can't
    /// use the `openURL` it reads, which comes from outside the modifier. It owns a
    /// confirmer instead, passes it here and calls `request(_:)`.
    func confirmExternalLinks(_ confirmer: ExternalLinkConfirmer? = nil) -> some View {
        modifier(ExternalLinkConfirmation(provided: confirmer))
    }
}
