//
//  LargeScreenSidebar.swift
//  Orrery
//

import SwiftUI

/// The card beside the chart: both Moon discs and every planet's heliocentric position.
struct LargeScreenSidebar: View {
    let snapshot: DaySnapshot?
    let theme: ThemeColors
    let openPlanet: (Int) -> Void
    
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let snapshot {
                moonSection(snapshot)
                Divider().overlay(theme.hairline)
                positionsSection(snapshot)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 200)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 22)
    }
    
    private func moonSection(_ snapshot: DaySnapshot) -> some View {
        let moon = MoonSummary(snapshot: snapshot)
        
        return VStack(alignment: .leading, spacing: 10) {
            LargeScreenSectionLabel(text: "Moon", theme: theme)
            
            Text(moon.phaseName)
                .font(.title2.weight(.semibold))
                .foregroundStyle(theme.ink)
            
            HStack(spacing: 10) {
                ForEach(MoonHemisphere.allCases, id: \.self) { hemisphere in
                    disc(for: hemisphere, moon: moon)
                }
            }
            
            if let nextPhase = moon.nextPhaseText {
                Text(nextPhase)
                    .font(.footnote)
                    .foregroundStyle(theme.muted)
            }
        }
        .padding(.horizontal, 6)
    }
    
    private func disc(for hemisphere: MoonHemisphere, moon: MoonSummary) -> some View {
        VStack(spacing: 8) {
            LargeScreenMoonDisc(fraction: moon.fraction, hemisphere: hemisphere)
            
            Text("\(hemisphere.label) \(moon.illuminatedPercent)%")
                .font(.caption.monospaced())
                .foregroundStyle(theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(LargeScreenStyle.chip(colorScheme), in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hemisphere.title)
        .accessibilityValue("\(moon.illuminatedPercent)% illuminated")
    }
    
    private func positionsSection(_ snapshot: DaySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            LargeScreenSectionLabel(text: "Heliocentric positions", theme: theme)
                .padding(.horizontal, 6)
                .padding(.bottom, 8)
            
            ForEach(Array(PlanetConfig.all.enumerated()), id: \.element.name) { index, config in
                if let value = snapshot.planetValue(named: config.name) {
                    AppButton {
                        openPlanet(index)
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(LargeScreenStyle.planetColor(config.name))
                                .frame(width: 12, height: 12)
                            Text(config.displayName)
                                .font(.body.weight(.medium))
                                .foregroundStyle(theme.ink)
                            Spacer()
                            Text(String(format: "%.1f°", value.angleDeg))
                                .font(.caption.monospaced())
                                .foregroundStyle(theme.muted)
                            Text(String(format: "%.2f AU", value.distanceAU))
                                .font(.caption.monospaced())
                                .foregroundStyle(theme.muted)
                                .frame(minWidth: 62, alignment: .trailing)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 9)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Both Moon discs on their own, shown under the chart in compact windows.
struct LargeScreenMoonButton: View {
    let snapshot: DaySnapshot
    let action: () -> Void
    
    var body: some View {
        let moon = MoonSummary(snapshot: snapshot)
        
        AppButton(action: action) {
            HStack(spacing: 24) {
                ForEach(MoonHemisphere.allCases, id: \.self) { hemisphere in
                    LargeScreenMoonDisc(fraction: moon.fraction, hemisphere: hemisphere)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Moon, \(moon.phaseName), \(moon.illuminatedPercent)% illuminated")
        .accessibilityHint("Shows Moon details and planet positions")
    }
}

/// The sidebar card as a sheet, for compact windows.
struct LargeScreenSidebarSheet: View {
    let snapshot: DaySnapshot?
    let theme: ThemeColors
    let openPlanet: (Int) -> Void
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            ScrollView {
                LargeScreenSidebar(snapshot: snapshot, theme: theme) { index in
                    dismiss()
                    openPlanet(index)
                }
            }
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    AppButton("Close", systemImage: "xmark", role: .cancel) {
                        dismiss()
                    }
                }
            }
        }
#if os(macOS)
        .frame(width: 360, height: 560)
#endif
    }
}

private struct LargeScreenMoonDisc: View {
    let fraction: Double
    let hemisphere: MoonHemisphere
    
    private static let size: CGFloat = 76
    
    var body: some View {
        ZStack {
            Circle().fill(ThemeColors.moonShadow)
            MoonPhaseShape(fraction: fraction)
                .fill(ThemeColors.moonLit)
                .scaleEffect(x: hemisphere.isMirrored ? -1 : 1, y: 1)
        }
        .frame(width: Self.size, height: Self.size)
        .clipShape(.circle)
    }
}
