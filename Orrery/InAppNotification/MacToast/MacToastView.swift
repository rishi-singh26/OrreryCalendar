//
//  MacToastView.swift
//  Orrery
//
//  Created by Rishi Singh on 13/12/26.
//

#if os(macOS)
import SwiftUI

/// The scene that gives every notification a window of its own. `MacToastPresenter` opens
/// them.
struct ToastWindow: Scene {
    static let id = "Mac-Toast"
    
    var body: some Scene {
        WindowGroup(id: Self.id, for: MacToast.self) { toast in
            if let toast = toast.wrappedValue {
                MacToastView(toast: toast)
            }
        }
        // Window customization
        .windowLevel(.floating)
        .windowStyle(.plain)
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        // Dragging is the card's own gesture: see `MacToastView`.
        .windowBackgroundDragBehavior(.disabled)
        .defaultLaunchBehavior(.suppressed)
        // No "New Window" menu item.
        .commandsRemoved()
    }
}

private struct MacToastView: View {
    let toast: MacToast
    
    @Environment(\.dismiss) private var dismiss
    /// The window is outside the app's `ThemeReader`, so it applies the Appearance
    /// setting itself.
    @AppStorage(AppStorageKeys.appearanceMode) private var appearanceMode: AppearanceMode = .system
    @State private var isVisible = false
    
    private var presenter: MacToastPresenter { .shared }
    private let animation = Animation.easeInOut(duration: MacToastPresenter.fadeDuration)
    
    var body: some View {
        // Nearly square, like Xcode's "Build Succeeded", growing for longer text or an action.
        CardLayout(minWidth: 152, maxWidth: 280, minHeight: 130, spacing: 18) {
            Message()
            if let actionTitle = toast.actionTitle {
                ActionButton(actionTitle)
            }
        }
        .padding(.horizontal, 24)
        // More at the top, where the close button is.
        .padding(.top, 40)
        .padding(.bottom, 16)
        .glassOrSurface(glass: .plain, material: .ultraThinMaterial, in: shape)
        // Only one that stays needs closing: the others go by themselves.
        .overlay(alignment: .topTrailing) {
            if toast.dismissDuration == nil {
                CloseButton()
                    .padding(10)
            }
        }
        // Draggable by any part of the card but its buttons. The window never becomes key,
        // so it has to accept the click that would otherwise only activate it.
        .contentShape(shape)
        .gesture(WindowDragGesture())
        .allowsWindowActivationEvents(true)
        // Room for the glass's own shadow.
        .padding(10)
        .background(WindowReader { presenter.windowResolved($0, for: toast.id) })
        .opacity(isVisible ? 1 : 0)
        .preferredColorScheme(appearanceMode.colorScheme)
        .onAppear {
            // It may have been removed before its window got here.
            guard presenter.isPresenting(toast.id) else {
                dismiss()
                return
            }
            withAnimation(animation, completionCriteria: .logicallyComplete) {
                isVisible = true
            } completion: {
                presenter.updateShadow(for: toast.id)
            }
        }
        // Automatic dismissal after the toast's duration.
        .task {
            guard let duration = toast.dismissDuration else { return }
            try? await Task.sleep(for: .seconds(duration))
            // Not from under the pointer of someone dragging it.
            while !Task.isCancelled, presenter.isHeld(toast.id) {
                try? await Task.sleep(for: .milliseconds(200))
            }
            guard !Task.isCancelled else { return }
            InAppNotificationManager.shared.removeNotification(toast.id)
        }
        // Every way of closing goes through the queue, and ends up here.
        .onChange(of: presenter.isPresenting(toast.id)) { _, isPresenting in
            guard !isPresenting else { return }
            withAnimation(animation, completionCriteria: .logicallyComplete) {
                isVisible = false
            } completion: {
                dismiss()
            }
        }
    }
    
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 28, style: .continuous)
    }
    
    private func Message() -> some View {
        VStack(spacing: 24) {
            if let symbol = toast.symbol {
                Image(systemName: symbol)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 84)
                    .foregroundStyle(Color.secondary)
                    .accessibilityHidden(true)
            }
            
            VStack(spacing: 4) {
                Text(toast.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.primary)
                
                if let subtitle = toast.subtitle {
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(Color.secondary)
                }
            }
            .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
    }
    
    private func CloseButton() -> some View {
        AppButton {
            InAppNotificationManager.shared.removeNotification(toast.id)
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.secondary)
                .frame(width: 28, height: 28)
                .glassOrSurface(glass: .interactive, in: Circle())
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
    }
    
    /// Drawn here rather than with a system button style: these windows never become key,
    /// where a prominent system button looks disabled.
    private func ActionButton(_ title: String) -> some View {
        AppButton {
            presenter.performAction(of: toast.id)
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .frame(height: 28)
                .background(Color.accentColor, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

/// Puts the action under the message, both as wide as the message needs, within limits,
/// and centred in any height left over. A `VStack` can't do this: a button that fills the
/// width would stretch it to the limit. Nor would a `frame(maxWidth:)` cap it, as a window
/// sized to its content measures long text as a single line.
private struct CardLayout: Layout {
    let minWidth: CGFloat
    let maxWidth: CGFloat
    let minHeight: CGFloat
    let spacing: CGFloat
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = width(for: subviews)
        return CGSize(width: width, height: max(height(of: subviews, width: width), minHeight))
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let offered = ProposedViewSize(width: bounds.width, height: nil)
        var y = bounds.minY + (bounds.height - height(of: subviews, width: bounds.width)) / 2
        for subview in subviews {
            subview.place(at: CGPoint(x: bounds.midX, y: y), anchor: .top, proposal: offered)
            y += subview.sizeThatFits(offered).height + spacing
        }
    }
    
    private func height(of subviews: Subviews, width: CGFloat) -> CGFloat {
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        return heights.reduce(0, +) + spacing * CGFloat(max(subviews.count - 1, 0))
    }
    
    /// The message's width, which is the first subview's.
    private func width(for subviews: Subviews) -> CGFloat {
        let message = subviews.first?.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil)).width ?? 0
        return min(max(message.rounded(.up), minWidth), maxWidth)
    }
}

/// Reports the `NSWindow` this view lands in.
private struct WindowReader: NSViewRepresentable {
    let onResolve: (NSWindow) -> Void
    
    func makeNSView(context: Context) -> ReaderView {
        let view = ReaderView()
        view.onResolve = onResolve
        return view
    }
    
    func updateNSView(_ nsView: ReaderView, context: Context) {}
    
    final class ReaderView: NSView {
        var onResolve: ((NSWindow) -> Void)?
        
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            // Invisible until the presenter has moved it into place, and shows it.
            window.alphaValue = 0
            // The window isn't placed by SwiftUI yet, and placing it now would be undone.
            Task { @MainActor [weak self] in self?.onResolve?(window) }
        }
    }
}
#endif
