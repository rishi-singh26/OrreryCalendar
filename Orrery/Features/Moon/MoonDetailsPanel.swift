//
//  MoonDetailsPanel.swift
//  Orrery
//
//  The iPhone layouts' way into the Moon details: the Moon discs as a button, and what
//  the panel it opens shows.
//

#if os(iOS)
import SwiftUI

/// `MoonPhaseRow` as a button that opens the Moon details panel, or closes it.
struct MoonPhaseButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let viewModel: ContentViewModel
    let snapshot: DaySnapshot
    let theme: ThemeColors
    let sizeMultiplier: CGFloat
    var horizontal = true
    
    var body: some View {
        let moon = MoonSummary(snapshot: snapshot)
        
        AppButton {
            withAnimation(viewModel.effectiveAnimation(reduceMotion: reduceMotion)) {
                viewModel.toggleControlPresentation(.moonDetails)
            }
        } label: {
            MoonPhaseRow(moonPhaseDeg: snapshot.moonPhaseDeg, theme: theme, sizeMultiplier: sizeMultiplier, horizontal: horizontal)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Moon, \(moon.phaseName), \(moon.illuminatedPercent)% illuminated")
        .accessibilityHint("Shows Moon details and planet positions")
    }
}

/// The large screen's sidebar, scrolling inside a panel. Choosing a planet swaps the
/// panel for that planet's details.
struct MoonDetailsPanelContent: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppStorageKeys.selectedPlanetIndex) private var selectedPlanetIndex: Int = 2
    
    let viewModel: ContentViewModel
    let snapshot: DaySnapshot?
    let colorScheme: ColorScheme
    
    var body: some View {
        ScrollView {
            LargeScreenSidebar(
                snapshot: snapshot,
                // The sidebar's own colors, as on the large screen.
                theme: colorScheme == .dark ? .largeScreenDark : .largeScreenLight,
                openPlanet: openPlanet
            )
        }
    }
    
    private func openPlanet(_ index: Int) {
        selectedPlanetIndex = index
        withAnimation(viewModel.effectiveAnimation(reduceMotion: reduceMotion)) {
            viewModel.controlPresentationState = .planets
        }
    }
}
#endif
