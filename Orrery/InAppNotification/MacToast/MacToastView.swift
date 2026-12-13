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
    private let animation = Animation.easeInOut(duration: 0.25)
    
    var body: some View {
        CardLayout(minWidth: 220, maxWidth: 360, spacing: 18) {
            Message()
            Buttons()
        }
        .padding([.top, .horizontal], 20)
        // Less than the other edges: the buttons' flat lower edge makes the same space
        // look larger.
        .padding(.bottom, 14)
        .glassOrSurface(glass: .plain, material: .ultraThinMaterial, in: shape)
        // Draggable by any part of the card but its buttons. The window never becomes key,
        // so it has to accept the click that would otherwise only activate it.
        .contentShape(shape)
        .gesture(WindowDragGesture())
        .allowsWindowActivationEvents(true)
        // Room for the glass's shadow.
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
            withAnimation(animation) { isVisible = true }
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
        RoundedRectangle(cornerRadius: 20, style: .continuous)
    }
    
    private func Message() -> some View {
        VStack(spacing: 15) {
            if let symbol = toast.symbol {
                Image(systemName: symbol)
                    .font(.system(size: 50))
                    .foregroundStyle(toast.type == .neutral ? Color.primary : toast.type.color)
                    .accessibilityHidden(true)
            }
            
            VStack(spacing: 4) {
                Text(toast.title)
                    .font(.system(size: 16))
                    .foregroundStyle(Color.primary)
                
                if let subtitle = toast.subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(Color.secondary)
                }
            }
            .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
    }
    
    /// "Close", with the action to its right when there is one.
    private func Buttons() -> some View {
        HStack(spacing: 10) {
            CardButton("Close", isPrimary: false) {
                InAppNotificationManager.shared.removeNotification(toast.id)
            }
            
            if let actionTitle = toast.actionTitle {
                CardButton(actionTitle, isPrimary: true) {
                    presenter.performAction(of: toast.id)
                }
            }
        }
    }
    
    /// Drawn here rather than with a system button style: these windows never become key,
    /// where a prominent system button looks disabled.
    private func CardButton(_ title: String, isPrimary: Bool, action: @escaping () -> Void) -> some View {
        AppButton(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isPrimary ? Color.white : Color.primary)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .frame(height: 32)
                .background(isPrimary ? Color.accentColor : Color.primary.opacity(0.1), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

/// Puts the buttons under the message, both as wide as the message needs, within limits.
/// A `VStack` can't do this: buttons that fill the width would stretch it to the limit.
/// Nor would a `frame(maxWidth:)` cap it, as a window sized to its content measures long
/// text as a single line.
private struct CardLayout: Layout {
    let minWidth: CGFloat
    let maxWidth: CGFloat
    let spacing: CGFloat
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = width(for: subviews)
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        return CGSize(width: width, height: heights.reduce(0, +) + spacing * CGFloat(max(subviews.count - 1, 0)))
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let offered = ProposedViewSize(width: bounds.width, height: nil)
        var y = bounds.minY
        for subview in subviews {
            subview.place(at: CGPoint(x: bounds.midX, y: y), anchor: .top, proposal: offered)
            y += subview.sizeThatFits(offered).height + spacing
        }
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
