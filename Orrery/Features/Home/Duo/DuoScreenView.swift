//
//  DuoScreenView.swift
//  Orrery
//
//  The iPhone Duo layout, for both displays and every pose, following Apple's
//  "Designing for iPhone Duo" guidelines:
//  - A split `ArrangementView` holds the chart and the date controls. It puts them side by
//    side when the area is wider than tall, stacks them otherwise, and keeps them clear of
//    the fold when the device is partially open.
//  - Actions are standard toolbar items, so the system can move them to the side.
//  - The date picker is a popover, which the system keeps clear of the fold.
//  - Planet details, saved dates, settings and Moon details are a panel over everything but
//    the toolbar (`DuoPanel`). On the inner display, all but planet details take only the
//    trailing side.
//

#if os(iOS)
import SwiftUI
import SwiftData

@available(iOS 27.1, *)
struct DuoScreenView: View {
    @Environment(DataController.self) private var dataController
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(AppStorageKeys.showOrbits) private var showOrbits = true
    @AppStorage(AppStorageKeys.showLabels) private var showLabels = true
    @AppStorage(AppStorageKeys.showSunHalo) private var showSunHalo = true
    @AppStorage(AppStorageKeys.autoPlayEnabled) private var autoPlayEnabled = true

    @State private var viewModel = ContentViewModel()
    @State private var isInnerDisplay = false

    /// Width of the saved dates and settings panel on the inner display.
    private let narrowPanelWidth: CGFloat = 420
    /// The inner display's content is longer than this on both sides; the outer display's isn't.
    private let innerDisplayMinLength: CGFloat = 550

    var body: some View {
        let snapshot = dataController.snapshot(for: viewModel.selectedDate)
        ThemeReader { theme, colorScheme in
            let state = viewModel.controlPresentationState
            // `nil` covers the whole width: planet details, and everything on the outer display.
            let panelWidth = isInnerDisplay && state != .planets ? narrowPanelWidth : nil
            let isContentCovered = state.isDuoPanel && panelWidth == nil

            // The navigation container goes around the arrangement view, never inside it.
            NavigationStack {
                ArrangementView {
                    DuoChartPane(viewModel: viewModel, snapshot: snapshot, theme: theme)
                        // Side by side, the chart gets the larger share.
                        .splitArrangementLayoutRatio(idealHorizontal: 0.58)
                } secondary: {
                    DuoControlsPane(viewModel: viewModel, snapshot: snapshot, theme: theme)
                        // Stacked, the controls get the height they need and the chart the rest.
                        .splitArrangementLayoutSize(minHeight: DuoControlsPane.minStackedHeight, idealHeight: DuoControlsPane.minStackedHeight)
                }
                .arrangementViewStyle(.split)
                // Only the bottom: the other safe area edges keep it clear of the toolbar.
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .leading) {
                    DuoEdgeNotches(viewModel: viewModel, theme: theme)
                }
                .onGeometryChange(for: Bool.self) {
                    min($0.size.width, $0.size.height) > innerDisplayMinLength
                } action: {
                    isInnerDisplay = $0
                }
                // Hide what the panel covers, so the timeline card's corner doesn't
                // show past the panel's rounder one, and keep VoiceOver off it.
                .opacity(isContentCovered ? 0 : 1)
                .accessibilityHidden(isContentCovered)
                // Inside the navigation stack, so the panel stops at the toolbar.
                .overlayPreferenceValue(DuoTimelineSlotKey.self) { timelineSlot in
                    DuoPanel(viewModel: viewModel, theme: theme, colorScheme: colorScheme, snapshot: snapshot, timelineSlot: timelineSlot, width: panelWidth)
                }
                // The background runs under the bars and camera; content stays in the safe area.
                .background { BackgroundView().ignoresSafeArea() }
                .toolbar {
                    DuoToolbar(
                        viewModel: viewModel,
                        dataController: dataController,
                        modelContext: modelContext,
                        snapshot: snapshot,
                        colorScheme: colorScheme,
                        showOrbits: showOrbits,
                        showLabels: showLabels,
                        showSunHalo: showSunHalo,
                        autoPlayEnabled: autoPlayEnabled,
                        animation: viewModel.effectiveAnimation(reduceMotion: reduceMotion)
                    )
                }
                .toolbarTitleDisplayMode(.inline)
            }
        }
        // `.includingCurrentState` because this view replaces `SmallScreenView` after
        // launch, possibly once the controller is already ready.
        .environment(\.userInteractionHandler, UserInteractionHandler(owner: viewModel) { [viewModel] in viewModel.autoPlayInteractionOccurred() })
        .sheet(item: $viewModel.orreryShareRequest) { ShareCardSheet(request: $0) }
        .contentLifecycle(viewModel: viewModel, observing: .includingCurrentState)
        .extendRangeToast(viewModel: viewModel) {
            withAnimation(viewModel.effectiveAnimation(reduceMotion: reduceMotion)) {
                viewModel.controlPresentationState = .settings
            }
        }
    }
}

@available(iOS 27.1, *)
#Preview {
    let modelContainer = try! ModelContainerFactory.make(inMemory: true)
    DuoScreenView()
        .environment(DataController(modelContainer: modelContainer))
        .modelContainer(modelContainer)
}
#endif
