//
//  DuoPanel.swift
//  Orrery
//
//  `DuoScreenView`'s timeline and its planet details, saved dates and settings, set up like
//  `SmallScreenView`'s controls bar: one glass card holds the timeline, grows to cover the screen
//  up to the toolbar with the panel's content inside, and shrinks back when closed by its X
//  button. It isn't a sheet, which the system won't make full width. On the inner display,
//  saved dates and settings take only the trailing side.
//

#if os(iOS)
import SwiftUI

extension ControlPresentationState {
    /// Whether `DuoScreenView` shows this in `DuoPanel`. The date picker is a popover on
    /// its toolbar button instead, in `DuoToolbar`.
    var isDuoPanel: Bool {
        switch self {
        case .planets, .savedItems, .settings, .moonDetails: true
        case .none, .datePicker: false
        }
    }
}

/// The timeline card's size, shared by the slot `DuoControlsPane` reserves for it and the
/// card `DuoPanel` draws there.
enum DuoTimeline {
    static let height: CGFloat = 64
    static let verticalPadding: CGFloat = 8
    static var cardHeight: CGFloat { height + verticalPadding * 2 }
}

/// Where `DuoControlsPane` reserves room for the timeline. An anchor, so `DuoPanel` reads it
/// in the same layout pass and the card never trails its slot when the layout changes.
struct DuoTimelineSlotKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

@available(iOS 27.1, *)
struct DuoPanel: View {
    @Environment(DataController.self) private var dataController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let viewModel: ContentViewModel
    let theme: ThemeColors
    let colorScheme: ColorScheme
    let snapshot: DaySnapshot?
    /// Where the timeline sits in `DuoControlsPane`: the card's frame while no panel is open.
    let timelineSlot: Anchor<CGRect>?
    /// Narrows the card and docks it on the trailing side. `nil` covers the whole width.
    let width: CGFloat?

    private let outerPadding: CGFloat = 6
    /// Follows the display's own corners, inset by `outerPadding`, so it fits both displays.
    /// Uniform, so the corners away from the screen's edges match the ones at them.
    private let panelShape = ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)

    var body: some View {
        GeometryReader { proxy in
            let fullFrame = CGRect(origin: .zero, size: proxy.size).insetBy(dx: outerPadding, dy: outerPadding)
            let cardWidth = min(width ?? fullFrame.width, fullFrame.width)
            let cardFrame = CGRect(x: fullFrame.maxX - cardWidth, y: fullFrame.minY, width: cardWidth, height: fullFrame.height)

            let state = viewModel.controlPresentationState
            let isOpen = state.isDuoPanel
            let restFrame = timelineSlot.map { proxy[$0] } ?? .zero
            let frame = isOpen ? cardFrame : restFrame

            // Tapping outside the card closes it, as tapping the chart does on the small screen.
            if isOpen {
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture(perform: close)
                    .accessibilityHidden(true)
            }

            // Always mounted: opening resizes it, and only its content changes.
            ZStack {
                // An overlay, so the timeline's own size doesn't size the card.
                Color.clear
                    .overlay(alignment: .topLeading) {
                        timeline.frame(width: restFrame.width, height: restFrame.height, alignment: .top)
                    }
                    .opacity(isOpen ? 0 : 1)
                    .allowsHitTesting(!isOpen)
                    .accessibilityHidden(isOpen)

                // One card for all four, so switching between them only swaps its content.
                content(for: state)
            }
            // With Reduce Motion the card changes size at once and only its content fades.
            .transaction(value: state) { if reduceMotion { $0.animation = viewModel.effectiveAnimation(reduceMotion: true) } }
            .frame(width: frame.width, height: frame.height)
            .glassOrSurface(glass: .tinted(ThemeColors.controlsBarTint), in: panelShape)
            .clipShape(panelShape)
            // Lays the card's contents out with it while it resizes, not ahead of it.
            .geometryGroup()
            .position(x: frame.midX, y: frame.midY)
            // Until the timeline's slot exists.
            .opacity(restFrame.isEmpty && !isOpen ? 0 : 1)
            .transaction(value: frame) { if reduceMotion { $0.animation = nil } }
        }
        // Only the bottom: the other safe area edges keep it clear of the toolbar.
        .ignoresSafeArea(edges: .bottom)
    }

    /// Mounted only once `snapshot` exists, so `ScrubTimelineView`'s one-time positioning
    /// sees the cached range's real bounds.
    @ViewBuilder
    private var timeline: some View {
        Group {
            if snapshot != nil {
                DateScrubTimeline(
                    selectedDate: viewModel.dateBinding(dataController: dataController),
                    minDate: dataController.startDate,
                    maxDate: dataController.endDate,
                    theme: theme
                )
            } else {
                Color.clear.frame(height: DuoTimeline.height)
            }
        }
        .padding(.vertical, DuoTimeline.verticalPadding)
    }

    @ViewBuilder
    private func content(for state: ControlPresentationState) -> some View {
        switch state {
        case .planets:
            PlanetDetailView(
                selectedDate: viewModel.dateBinding(dataController: dataController),
                theme: theme,
                onClose: close,
                modelHeightFraction: 0.45,
                isOnGlass: true,
                showsShareButton: false,
                shareTrigger: viewModel.planetShareTrigger
            )
            .transition(viewModel.effectiveTransition(reduceMotion: reduceMotion))
        case .savedItems:
            chrome {
                SavedListView { date in
                    viewModel.jumpToDate(date, dataController: dataController)
                    close()
                }
                .scrollContentBackground(.hidden)
            }
        case .settings:
            chrome {
                SettingsPanel()
                    .scrollContentBackground(.hidden)
            }
        case .moonDetails:
            // Without `chrome`'s margins: those are for lists, and the sidebar has its own padding.
            SmallScreenPanelChrome(
                colorScheme: colorScheme,
                transition: viewModel.effectiveTransition(reduceMotion: reduceMotion),
                onClose: close
            ) {
                MoonDetailsPanelContent(viewModel: viewModel, snapshot: snapshot, colorScheme: colorScheme)
            }
        case .none, .datePicker:
            EmptyView()
        }
    }

    private func chrome(@ViewBuilder content: @escaping () -> some View) -> some View {
        SmallScreenPanelChrome(
            colorScheme: colorScheme,
            transition: viewModel.effectiveTransition(reduceMotion: reduceMotion),
            onClose: close,
            content: {
                content()
                    // Set on both sides: here the system drops the lists' trailing margin.
                    .contentMargins(.horizontal, 16, for: .scrollContent)
            }
        )
    }

    private func close() {
        withAnimation(viewModel.effectiveAnimation(reduceMotion: reduceMotion)) {
            viewModel.controlPresentationState = .none
        }
    }
}
#endif
