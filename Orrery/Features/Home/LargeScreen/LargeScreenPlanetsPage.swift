//
//  LargeScreenPlanetsPage.swift
//  Orrery
//

import SwiftUI

/// `LargeScreenView`'s Planets page: the selected planet's 3D model beside its
/// measurements on `date`, with a planet picker underneath.
struct LargeScreenPlanetsPage: View {
    @Environment(DataController.self) private var dataController
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppStorageKeys.selectedPlanetIndex) private var selectedPlanetIndex: Int = 2
    
    let date: Date
    let theme: ThemeColors
    let isCompact: Bool
    /// `viewModel.planetShareTrigger`: a change means the toolbar's Share was tapped.
    let shareTrigger: Int
    
    @State private var pose = PlanetModelPose()
    @State private var shareRequest: PlanetShareRequest?
    @State private var isSpinning = true
    @State private var resetTrigger = 0
    @State private var tabs: [GlassSegmentedControl.Tab] = PlanetConfig.all.map { .init(title: $0.displayName) }
    
    private var index: Int {
        max(min(selectedPlanetIndex, PlanetConfig.all.count - 1), 0)
    }
    
    private var planet: PlanetConfig { PlanetConfig.all[index] }
    
    var body: some View {
        let spacing = LargeScreenStyle.spacing(isCompact: isCompact)
        
        return VStack(spacing: spacing) {
            if isCompact {
                ScrollView {
                    VStack(spacing: spacing) {
                        modelCard.frame(height: 460)
                        measurementsCard
                    }
                }
                .scrollIndicators(.hidden)
                // Without this the cards are cut off square where they scroll out.
                .clipShape(.rect(cornerRadius: LargeScreenStyle.cardCornerRadius))
            } else {
                HStack(spacing: 24) {
                    modelCard
                    ScrollView { measurementsCard }
                        .largeScreenCard()
                }
            }
            
            planetPicker
        }
        .onChange(of: shareTrigger) { _, _ in
            shareRequest = PlanetShareRequest(
                planet: planet,
                date: date,
                value: dataController.snapshot(for: date)?.planetValue(named: planet.name),
                colorScheme: colorScheme,
                pose: pose
            )
        }
        .sheet(item: $shareRequest) { ShareCardSheet(request: $0) }
    }
    
    private var modelCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    LargeScreenSectionLabel(text: planet.tagline, theme: theme)
                    Text(planet.displayName)
                        .font(.system(size: 48, weight: .bold))
                        .foregroundStyle(theme.ink)
                }
                
                Spacer()
                
                AppButton {
                    resetTrigger += 1
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .buttonStyle(LargeScreenButtonStyle(theme: theme))
                .help("Reset View")
                .accessibilityLabel("Reset view")
                
                AppButton {
                    isSpinning.toggle()
                } label: {
                    Image(systemName: isSpinning ? "pause.fill" : "play.fill")
                }
                .buttonStyle(LargeScreenButtonStyle(theme: theme))
                .help(isSpinning ? "Stop Rotation" : "Rotate")
                .accessibilityLabel(isSpinning ? "Stop rotation" : "Rotate")
            }
            
            USDZRenderView(name: planet.displayName, isPlaying: isSpinning, resetTrigger: resetTrigger, pose: pose)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            HStack(spacing: 10) {
                stepButton(to: (index + PlanetConfig.all.count - 1) % PlanetConfig.all.count, isForward: false)
                stepButton(to: (index + 1) % PlanetConfig.all.count, isForward: true)
            }
        }
        .padding(isCompact ? 16 : 28)
        .largeScreenCard()
    }
    
    private func stepButton(to target: Int, isForward: Bool) -> some View {
        AppButton {
            selectedPlanetIndex = target
        } label: {
            HStack(spacing: 8) {
                if !isForward { Image(systemName: "chevron.left") }
                Text(PlanetConfig.all[target].displayName)
                if isForward { Image(systemName: "chevron.right") }
            }
        }
        .buttonStyle(LargeScreenButtonStyle(theme: theme))
        .accessibilityLabel("\(isForward ? "Next" : "Previous") planet, \(PlanetConfig.all[target].displayName)")
    }
    
    private var measurementsCard: some View {
        let card = VStack(alignment: .leading, spacing: 0) {
            LargeScreenSectionLabel(text: "On \(SelectedDateTitleText.string(from: date))", theme: theme)
                .padding(.bottom, 6)
            
            ForEach(measurements) { row in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text(row.label)
                        .foregroundStyle(theme.muted)
                    Spacer()
                    Text(row.value)
                        .fontWeight(.semibold)
                        .foregroundStyle(theme.ink)
                        .multilineTextAlignment(.trailing)
                }
                .font(.caption.monospaced())
                .padding(.vertical, isCompact ? 10 : 14)
                .overlay(alignment: .bottom) { theme.hairline.frame(height: 1) }
            }
        }
        .padding(.horizontal, isCompact ? 16 : 28)
        .padding(.vertical, isCompact ? 16 : 24)
        
        return Group {
            if isCompact {
                card.largeScreenCard()
            } else {
                card
            }
        }
    }
    
    private var measurements: [PlanetMeasurement] {
        PlanetMeasurementsProvider.detailedMeasurements(
            for: planet, on: date, value: dataController.snapshot(for: date)?.planetValue(named: planet.name)
        )
    }
    
    private var planetPicker: some View {
        GlassSegmentedControl(
            config: .init(tint: .accentColor),
            selection: $selectedPlanetIndex,
            tabs: $tabs
        )
        .clipShape(.capsule)
        .padding(5)
        .glassOrSurface(in: .capsule)
    }
}
