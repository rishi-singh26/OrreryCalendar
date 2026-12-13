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
    }
    
    private var modelCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    LargeScreenSectionLabel(text: tagline, theme: theme)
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
            
            USDZRenderView(name: planet.displayName, isPlaying: isSpinning, resetTrigger: resetTrigger)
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
    
    /// The provider's rows, with the longitude, light travel time and radius the large
    /// screen also shows placed after the distance from the Sun.
    private var measurements: [PlanetMeasurement] {
        var rows = PlanetMeasurementsProvider.measurements(for: planet, on: date)
        var extra: [PlanetMeasurement] = []
        if let value = dataController.snapshot(for: date)?.planetValue(named: planet.name) {
            extra.append(PlanetMeasurement(id: "longitude", label: "Ecliptic Longitude", value: String(format: "%.1f°", value.angleDeg)))
            // Light takes 8.317 minutes to travel 1 AU.
            extra.append(PlanetMeasurement(id: "light-time", label: "Sunlight Travel Time", value: String(format: "%.1f min", value.distanceAU * 8.317)))
        }
        extra.append(PlanetMeasurement(id: "radius", label: "Mean Radius", value: "\(meanRadiusKm.formatted()) km"))
        
        let insertionIndex = rows.firstIndex { $0.id == "distance-sun" }.map { $0 + 1 } ?? rows.endIndex
        rows.insert(contentsOf: extra, at: insertionIndex)
        return rows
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
    
    private var tagline: String {
        switch planet.name {
        case "mercury": "Closest to the Sun"
        case "venus": "Wrapped in cloud"
        case "earth": "Home"
        case "mars": "The red planet"
        case "jupiter": "The largest planet"
        case "saturn": "The ringed giant"
        case "uranus": "The tilted ice giant"
        default: "The farthest planet"
        }
    }
    
    private var meanRadiusKm: Int {
        switch planet.name {
        case "mercury": 2_440
        case "venus": 6_052
        case "earth": 6_371
        case "mars": 3_390
        case "jupiter": 69_911
        case "saturn": 58_232
        case "uranus": 25_362
        default: 24_622
        }
    }
}
