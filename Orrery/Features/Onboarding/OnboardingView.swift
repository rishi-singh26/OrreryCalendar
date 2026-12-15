//
//  OnboardingView.swift
//  Orrery
//
//  The Welcome sheet of a new install and the What's New sheet of an update. Its parts
//  appear one after another, and only Continue closes it.
//

import SwiftUI

struct OnboardingView: View {
    let kind: OnboardingKind
    let cards: [OnboardingCard]
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The sheet can be presented from above the app's `ThemeReader`, so it applies the
    /// Appearance setting itself.
    @AppStorage(AppStorageKeys.appearanceMode) private var appearanceMode: AppearanceMode = .system

    @State private var showIcon = false
    @State private var showTitle = false
    @State private var shownCards = 0
    @State private var showFooter = false

    var body: some View {
        bodyContent.confirmExternalLinks()
    }

    @ViewBuilder
    private var bodyContent: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Image("Primary")
                        .resizable()
                        .frame(width: 100, height: 100)
                        // Less room around it on iPhone, so that more cards fit. The negative
                        // value takes back part of the stack's spacing below.
                        .padding(.top, DeviceType.isIphone ? 16 : 40)
                        .padding(.bottom, DeviceType.isIphone ? -8 : 40)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                        .modifier(BlurSlide(show: showIcon, slides: !reduceMotion))

                    Text(kind == .welcome ? "Welcome to Orrery" : "What's New in Orrery")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                        .modifier(BlurSlide(show: showTitle, slides: !reduceMotion))

                    ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                        row(card)
                            .modifier(BlurSlide(show: index < shownCards, slides: !reduceMotion))
                    }

                    // Pinned at these sizes, it would leave no room for the rest.
                    if dynamicTypeSize.isAccessibilitySize {
                        agreement
                            .modifier(BlurSlide(show: showFooter, slides: !reduceMotion))
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)

            footer
                .modifier(BlurSlide(show: showFooter, slides: !reduceMotion))
        }
        .frame(maxWidth: 330)
        .fontDesign(.rounded)
        .tint(.accentColor)
        // A tap on a part that hasn't appeared yet shouldn't do anything.
        .allowsHitTesting(showFooter)
        .task { await reveal() }
        .modifier(SheetSizing())
        .interactiveDismissDisabled()
        .presentationCornerRadius(45)
        .preferredColorScheme(appearanceMode.colorScheme)
    }

    private func row(_ card: OnboardingCard) -> some View {
        // At accessibility sizes the symbol outgrows a column beside the text.
        let stacks = dynamicTypeSize.isAccessibilitySize
        let layout = stacks
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))

        return layout {
            Image(systemName: card.symbol)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .symbolVariant(.fill)
                .frame(width: stacks ? nil : 45)
                .offset(y: stacks ? 0 : 10)
                .accessibilityHidden(true)

            VStack(alignment: .leading) {
                Text(card.title)
                    .font(.title3)
                Text(card.subtitle)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var agreement: some View {
        // Built as a `String` first. A literal passed straight to `LocalizedStringKey`
        // keeps each interpolated URL as a placeholder, so the links go nowhere.
        let markdown = "By using Orrery, you agree to\n**[Privacy Policy](\(AppLinks.privacyPolicyURL.absoluteString))** and **[Terms of Service](\(AppLinks.termsOfServiceURL.absoluteString))**"

        return Text(LocalizedStringKey(markdown))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            if !dynamicTypeSize.isAccessibilitySize {
                agreement
            }

            AppButton(action: onContinue) {
                Text("Continue")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
#if os(macOS)
                    .padding(.vertical, 8)
#else
                    .padding(.vertical, 4)
#endif
            }
            .prominentGlassButtonStyle()
            .buttonBorderShape(.capsule)
            .keyboardShortcut(.defaultAction)
            // Hit testing doesn't stop the shortcut, so Return would close an unseen sheet.
            .disabled(!showFooter)
        }
    }

    private func reveal() async {
        guard !showFooter else { return }
        await animate(after: 0.35) { showIcon = true }
        await animate(after: 0.2) { showTitle = true }
        try? await Task.sleep(for: .seconds(0.2))
        for index in cards.indices {
            await animate(after: Double(index) * 0.1) { shownCards = index + 1 }
        }
        await animate(after: 0.2) { showFooter = true }
    }

    private func animate(after delay: Double, _ change: () -> Void) async {
        try? await Task.sleep(for: .seconds(delay))
        withAnimation(.smooth, change)
    }
}

/// Hidden content is blurred and lower down; with Reduce Motion it only fades.
private struct BlurSlide: ViewModifier {
    let show: Bool
    let slides: Bool

    func body(content: Content) -> some View {
        content
            // Blurs the group as one, not each view in it.
            .compositingGroup()
            .blur(radius: show || !slides ? 0 : 10)
            .opacity(show ? 1 : 0)
            .offset(y: show || !slides ? 0 : 100)
    }
}

private struct SheetSizing: ViewModifier {
#if os(iOS)
    /// An iPhone with a Home button has no inset to keep Continue off the bottom edge.
    @State private var needsBottomPadding = false
#endif

    func body(content: Content) -> some View {
#if os(macOS)
        content
            .padding([.horizontal, .bottom], 20)
            .frame(width: 370, height: 710)
#else
        if DeviceType.isIpad {
            content
                .padding([.horizontal, .bottom], 25)
                // A scroll view has no height of its own to fit to. A shorter window
                // still gets a shorter sheet.
                .frame(idealHeight: 890)
                .presentationSizing(.fitted)
        } else {
            content
                .padding(.horizontal, 20)
                .padding(.bottom, needsBottomPadding ? 16 : 0)
                // Read outside that padding, so that adding it can't change the answer.
                .onGeometryChange(for: Bool.self) { $0.safeAreaInsets.bottom == 0 } action: {
                    needsBottomPadding = $0
                }
        }
#endif
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            OnboardingView(kind: .welcome, cards: OnboardingContent.welcome) {}
        }
}
