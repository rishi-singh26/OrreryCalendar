//
//  LargeScreenView.swift
//  Orrery
//
//  Created by Rishi Singh on 02/09/26.
//

import SwiftUI
import SwiftData

struct LargeScreenView: View {
    @Environment(DataController.self) private var dataController
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
#if os(macOS)
    @Environment(\.openSettings) private var openSettings
#endif
    
    @AppStorage(AppStorageKeys.showOrbits) private var showOrbits = true
    @AppStorage(AppStorageKeys.showLabels) private var showLabels = true
    @AppStorage(AppStorageKeys.showSunHalo) private var showSunHalo = true
    @AppStorage(AppStorageKeys.autoPlayEnabled) private var autoPlayEnabled = true
    @AppStorage(AppStorageKeys.syncPlanetDetailDate) private var syncPlanetDetailDate = true
    @AppStorage(AppStorageKeys.selectedPlanetIndex) private var selectedPlanetIndex: Int = 2
    
    @State private var viewModel = ContentViewModel()
    /// The Planets page's own date, used while "Sync Planet Detail Date" is off. Re-seeded
    /// from the main selection each time the page opens.
    @State private var planetDate = UTCDay.todayAsUTCMidnight()
    @State private var width: CGFloat = 0
    /// The sheet standing in for the sidebar in compact windows.
    @State private var showSidebarSheet = false
    
    /// Below this width the window is "narrow" and gets a slimmer sidebar.
    private static let narrowWidth: CGFloat = 1100
    /// Below this width the sidebar moves into a sheet and the Planets page cards stack.
    private static let compactWidth: CGFloat = 700
    /// Below this width the toolbar's items don't all fit, so on iPad they move into a menu.
    private static let toolbarMenuWidth: CGFloat = 760
    
    private var isNarrow: Bool { width < Self.narrowWidth }
    private var isCompact: Bool { width < Self.compactWidth }
    private var usesToolbarMenu: Bool {
#if os(iOS)
        width > 0 && width < Self.toolbarMenuWidth
#else
        false
#endif
    }
    
    /// Whether the Planets page is showing a date of its own.
    private var usesPlanetDate: Bool {
        viewModel.showPlanetsView && !syncPlanetDetailDate
    }
    
    var body: some View {
        // Looked up once per body evaluation and handed to both the main content and
        // the toolbar below, rather than each independently calling
        // `dataController.snapshot(for:)` (a `UTCDay` calendar-based lookup).
        let snapshot = dataController.snapshot(for: viewModel.selectedDate)
        ThemeReader { theme, colorScheme in
            let palette: ThemeColors = colorScheme == .dark ? .largeScreenDark : .largeScreenLight
            NavigationStack {
                ZStack {
                    BackgroundView()
                        .ignoresSafeArea()
                    
                    VStack(spacing: LargeScreenStyle.spacing(isCompact: isCompact)) {
                        PageContent(snapshot: snapshot, theme: palette)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        
                        TimelineBar(snapshot: snapshot, theme: palette)
                    }
                    .padding([.horizontal, .bottom], isCompact ? 12 : 20)
                    .padding(.top, 8)
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
#if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
#endif
                .toolbar {
                    LargeScreenToolbar(
                        viewModel: viewModel,
                        dataController: dataController,
                        modelContext: modelContext,
                        snapshot: snapshot,
                        theme: theme,
                        palette: palette,
                        colorScheme: colorScheme,
                        showOrbits: showOrbits,
                        showLabels: showLabels,
                        showSunHalo: showSunHalo,
                        animation: viewModel.effectiveAnimation(reduceMotion: reduceMotion),
                        usesMenu: usesToolbarMenu,
                        toggleSettings: { presentSettings(toggle: true) }
                    )
                }
                .sheet(isPresented: $showSidebarSheet) {
                    LargeScreenSidebarSheet(snapshot: snapshot, theme: palette, openPlanet: openPlanet)
                }
#if os(iOS)
                // With the toolbar in a menu there's no button to anchor these popovers to.
                .sheet(isPresented: Binding(get: { usesToolbarMenu && viewModel.showSavedList }, set: { viewModel.showSavedList = $0 })) {
                    SavedListView { date in
                        viewModel.jumpToDate(date, dataController: dataController)
                    }
                }
                .sheet(isPresented: Binding(get: { usesToolbarMenu && viewModel.showSettings }, set: { viewModel.showSettings = $0 })) {
                    SettingsPanel()
                }
#endif
                .withInspector(isPresented: $viewModel.showSavedList) {
                    SavedListView { date in
                        viewModel.jumpToDate(date, dataController: dataController)
                    }
                }
            }
        }
#if os(macOS)
        // An 800 x 800 window: macOS adds the 52pt title bar on top of this height.
        .frame(minWidth: 800, minHeight: 748)
#endif
        .onChange(of: viewModel.showPlanetsView) { _, isShown in
            if isShown { planetDate = viewModel.selectedDate }
        }
        // `.includingCurrentState` because the controller is shared across windows: a window
        // opened after it's already ready never sees these values change, so it must
        // seed its selection and range thresholds from the current values on mount.
        .environment(\.userInteractionHandler, UserInteractionHandler(owner: viewModel) { [viewModel] in viewModel.autoPlayInteractionOccurred() })
        .sheet(item: $viewModel.orreryShareRequest) { ShareCardSheet(request: $0) }
        .contentLifecycle(viewModel: viewModel, observing: .includingCurrentState)
        .extendRangeToast(viewModel: viewModel) { presentSettings() }
    }
    
    @ViewBuilder
    private func PageContent(snapshot: DaySnapshot?, theme: ThemeColors) -> some View {
        if viewModel.showPlanetsView {
            LargeScreenPlanetsPage(
                date: usesPlanetDate ? dataController.clampedDate(planetDate) : viewModel.selectedDate,
                theme: theme,
                isCompact: isCompact,
                shareTrigger: viewModel.planetShareTrigger
            )
            .transition(viewModel.effectiveTransition(reduceMotion: reduceMotion))
        } else {
            OrreryPage(snapshot: snapshot, theme: theme)
                .transition(viewModel.effectiveTransition(reduceMotion: reduceMotion))
        }
    }
    
    @ViewBuilder
    private func OrreryPage(snapshot: DaySnapshot?, theme: ThemeColors) -> some View {
        let chart = LargeScreenChartArea(
            viewModel: viewModel, snapshot: snapshot, theme: theme,
            showOrbits: showOrbits, showLabels: showLabels, showSunHalo: showSunHalo,
            openPlanet: openPlanet
        )
        
        if isCompact {
            VStack(spacing: 16) {
                chart
                if let snapshot {
                    LargeScreenMoonButton(snapshot: snapshot) { showSidebarSheet = true }
                        .padding(.bottom, 12)
                }
            }
        } else {
            HStack(spacing: 24) {
                chart
                ScrollView { LargeScreenSidebar(snapshot: snapshot, theme: theme, openPlanet: openPlanet) }
                    .largeScreenCard()
                    .frame(width: isNarrow ? 300 : 360)
            }
        }
    }
    
    private func TimelineBar(snapshot: DaySnapshot?, theme: ThemeColors) -> some View {
        LargeScreenTimelineBar(
            viewModel: viewModel,
            date: usesPlanetDate
                ? Binding(get: { planetDate }, set: { planetDate = dataController.clampedDate($0) })
                : viewModel.dateBinding(dataController: dataController),
            jump: { date in
                if usesPlanetDate {
                    planetDate = dataController.clampedDate(date)
                } else {
                    viewModel.jumpToDate(date, dataController: dataController)
                }
            },
            // Auto Play moves the main date only, but stays pausable if it's already running.
            showsPlayButton: autoPlayEnabled && (!usesPlanetDate || viewModel.autoPlay.isPlaying),
            hasData: snapshot != nil,
            isCompact: isCompact,
            theme: theme,
            animation: viewModel.effectiveAnimation(reduceMotion: reduceMotion)
        )
    }
    
    private func openPlanet(_ index: Int) {
        selectedPlanetIndex = index
        withAnimation(viewModel.effectiveAnimation(reduceMotion: reduceMotion)) {
            viewModel.showPlanetsView = true
        }
    }
}

private extension LargeScreenView {
    /// macOS shows Settings in its own window (⌘,); iPad keeps the popover.
    func presentSettings(toggle: Bool = false) {
#if os(macOS)
        openSettings()
#else
        viewModel.showSettings = toggle ? !viewModel.showSettings : true
#endif
    }
}

#Preview {
    ContentView()
        .environment(DataController(modelContainer: try! ModelContainerFactory.make(inMemory: true)))
}
