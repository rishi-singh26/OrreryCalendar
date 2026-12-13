//
//  DuoPanes.swift
//  Orrery
//
//  The two sides of `DuoScreenView`'s arrangement view, and the scrubber notches that
//  overlay it. Neither side assumes a size or which side of the fold it's on.
//

#if os(iOS)
import SwiftUI
import SwiftData

/// Primary pane: the selected date and the orrery chart.
struct DuoChartPane: View {
    let viewModel: ContentViewModel
    let snapshot: DaySnapshot?
    let theme: ThemeColors

    @AppStorage(AppStorageKeys.showOrbits) private var showOrbits = true
    @AppStorage(AppStorageKeys.showLabels) private var showLabels = true
    @AppStorage(AppStorageKeys.showSunHalo) private var showSunHalo = true

    var body: some View {
        VStack(spacing: 12) {
            SelectedDateTitleText(date: viewModel.selectedDate)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)

            // Always mounted: `OrreryView` draws its own loading pose while `snapshot` is nil.
            OrreryView(
                snapshot: snapshot, showOrbits: showOrbits, showLabels: showLabels, showSunHalo: showSunHalo, theme: theme,
                aspectRatio: 1, dateChangeAnimationTrigger: viewModel.dateChangeAnimationTrigger
            )
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.vertical, 8)
    }
}

/// Secondary pane: Moon phases and the date timeline.
struct DuoControlsPane: View {
    /// Fits the Moon phases above the timeline without clipping either.
    static let minStackedHeight: CGFloat = 280
    
    @Environment(DataController.self) private var dataController

    let viewModel: ContentViewModel
    let snapshot: DaySnapshot?
    let theme: ThemeColors

    @AppStorage(AppStorageKeys.moonSizeScrub) private var moonSizeScrub: Double = 0.5
    /// Whether the space above the timeline is wider than tall.
    @State private var isMoonAreaWide = true

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                if let snapshot {
                    MoonPhaseButton(
                        viewModel: viewModel, snapshot: snapshot, theme: theme,
                        sizeMultiplier: viewModel.moonSizeMultiplier(forScrub: moonSizeScrub),
                        horizontal: isMoonAreaWide
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // As on the large screen: a column in a tall space, a row in a wide one.
            .onGeometryChange(for: Bool.self) {
                $0.size.width > $0.size.height
            } action: {
                isMoonAreaWide = $0
            }

            // Room for the timeline, which `DuoPanel` draws over it.
            Color.clear
                .frame(height: DuoTimeline.cardHeight)
                .anchorPreference(key: DuoTimelineSlotKey.self, value: .bounds) { $0 }
                .padding(.horizontal, 8)
        }
        .padding(.bottom, 8)
    }
}

/// Both scrubber notches, one above the other on the leading edge. The system toolbar
/// takes the trailing edge, and a notch has to touch a screen edge, so `DuoScreenView`
/// overlays these on the whole arrangement rather than on one pane.
struct DuoEdgeNotches: View {
    let viewModel: ContentViewModel
    let theme: ThemeColors

    @AppStorage(AppStorageKeys.autoPlayEnabled) private var autoPlayEnabled = true
    @AppStorage(AppStorageKeys.showMoonSizeScrubber) private var showMoonSizeScrubber = true
    @AppStorage(AppStorageKeys.autoPlayRate) private var autoPlayRate: AutoPlayRate = AutoPlayRate.defaultRate
    @AppStorage(AppStorageKeys.moonSizeScrub) private var moonSizeScrub: Double = 0.5

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MoonSizeScrubberNotch(scrub: $moonSizeScrub, theme: theme, isPresented: showMoonSizeScrubber)

            // Only shown while Auto Play is playing.
            AutoPlaySpeedNotch(rate: $autoPlayRate, isPresented: autoPlayEnabled && viewModel.autoPlay.isPlaying, side: .leading)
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
