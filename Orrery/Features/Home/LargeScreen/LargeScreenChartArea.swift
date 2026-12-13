//
//  LargeScreenChartArea.swift
//  Orrery
//

import SwiftUI

/// The orrery chart with the Moon readout above it. Clicking a planet opens its page.
struct LargeScreenChartArea: View {
    let viewModel: ContentViewModel
    let snapshot: DaySnapshot?
    let theme: ThemeColors
    let showOrbits: Bool
    let showLabels: Bool
    let showSunHalo: Bool
    let openPlanet: (Int) -> Void
    
    private static let maxChartSize: CGFloat = 720
    /// Wider than tall, so the labels beside the outer orbits aren't clipped.
    private static let chartAspectRatio: CGFloat = 1.2
    private static let planetHitSize: CGFloat = 28
#if os(macOS)
    private static let selectVerb = "Click"
#else
    private static let selectVerb = "Tap"
#endif
    
    var body: some View {
        // Always mounted — `OrreryView` shows its own loading pose while `snapshot` is nil.
        OrreryView(
            snapshot: snapshot, showOrbits: showOrbits, showLabels: showLabels, showSunHalo: showSunHalo, theme: theme,
            aspectRatio: Self.chartAspectRatio, dateChangeAnimationTrigger: viewModel.dateChangeAnimationTrigger
        )
        .overlay { planetButtons }
        .frame(maxWidth: Self.maxChartSize * Self.chartAspectRatio, maxHeight: Self.maxChartSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topLeading) { moonReadout }
        .overlay(alignment: .bottomLeading) {
            Text("Rings show orbit order, not scale. \(Self.selectVerb) a planet for details.")
                .font(.caption)
                .foregroundStyle(theme.muted)
                .frame(maxWidth: 240, alignment: .leading)
        }
    }
    
    /// Invisible hit targets over the planets `OrreryView` draws.
    private var planetButtons: some View {
        GeometryReader { proxy in
            let halfSize = OrreryGeometry.halfSize(for: proxy.size)
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let count = PlanetConfig.all.count
            
            ForEach(Array(PlanetConfig.all.enumerated()), id: \.element.name) { index, config in
                if let value = snapshot?.planetValue(named: config.name) {
                    AppButton {
                        openPlanet(index)
                    } label: {
                        Color.clear
                            .frame(width: Self.planetHitSize, height: Self.planetHitSize)
                            .contentShape(.circle)
                    }
                    .buttonStyle(.plain)
                    .help(config.displayName)
                    .accessibilityLabel("\(config.displayName), open details")
                    .position(OrreryGeometry.position(
                        orbitIndex: index, count: count, angleDeg: value.angleDeg, center: center, halfSize: halfSize
                    ))
                }
            }
        }
    }
    
    @ViewBuilder
    private var moonReadout: some View {
        if let snapshot {
            let moon = MoonSummary(snapshot: snapshot)
            VStack(alignment: .leading, spacing: 6) {
                Text("Phase: \(moon.shortPhaseName)")
                Text("Illumination: \(moon.illuminatedPercent)%")
                Text("Age: \(moon.ageText)")
                if let distance = moon.distanceText {
                    Text("Distance: \(distance)")
                }
            }
            .font(.caption.monospaced())
            .textCase(.uppercase)
            .foregroundStyle(theme.muted)
        }
    }
}
