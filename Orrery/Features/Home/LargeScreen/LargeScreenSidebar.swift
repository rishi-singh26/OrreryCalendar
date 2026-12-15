//
//  LargeScreenSidebar.swift
//  Orrery
//

import SwiftUI

/// The card beside the chart: both Moon discs and what each planet is doing in the
/// sky — where to look for it, its light-travel distance and retrograde state, with
/// the raw heliocentric numbers kept in each row's hover help.
struct LargeScreenSidebar: View {
    let snapshot: DaySnapshot?
    let theme: ThemeColors
    let openPlanet: (Int) -> Void

    @Environment(DataController.self) private var dataController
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
        let report = SkyReport(
            snapshot: snapshot,
            previousSnapshot: dataController.snapshot(for: UTCDay.previousDay(before: snapshot.date))
        )

        return VStack(alignment: .leading, spacing: 2) {
            LargeScreenSectionLabel(text: "In the sky", theme: theme)
                .padding(.horizontal, 6)
                .padding(.bottom, report.highlight == nil ? 8 : 2)

            if let highlight = report.highlight {
                Text(highlight)
                    .font(.footnote)
                    .foregroundStyle(theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
                    .padding(.bottom, 8)
            }

            ForEach(Array(PlanetConfig.all.enumerated()), id: \.element.name) { index, config in
                if let value = snapshot.planetValue(named: config.name) {
                    planetRow(config: config, value: value, info: report.info(for: config.name)) {
                        openPlanet(index)
                    }
                }
            }
        }
    }

    private func planetRow(
        config: PlanetConfig,
        value: PlanetValue,
        info: PlanetSkyInfo?,
        open: @escaping () -> Void
    ) -> some View {
        let isEarth = config.name == SkyReport.earthName

        return AppButton(action: open) {
            HStack(spacing: 12) {
                Circle()
                    .fill(LargeScreenStyle.planetColor(config.name))
                    .frame(width: 12, height: 12)
                Text(config.displayName)
                    .font(.body.weight(.medium))
                    .foregroundStyle(theme.ink)
                if info?.isRetrograde == true {
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .help("In retrograde: drifting backward against the stars")
                }
                Spacer()
                if let info {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(info.visibility.label)
                            .font(.caption)
                            .foregroundStyle(theme.ink)
                        Text(info.lightTimeText)
                            .font(.caption.monospaced())
                            .foregroundStyle(theme.muted)
                    }
                } else {
                    // Earth gets no sky info: you're standing on it.
                    Text(isEarth ? "You are here" : String(format: "%.2f AU", value.distanceAU))
                        .font(.caption)
                        .foregroundStyle(theme.muted)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 9)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // The raw numbers the rows used to show, kept for the curious.
        .help(
            String(format: "Heliocentric longitude %.1f° · %.2f AU from the Sun", value.angleDeg, value.distanceAU)
            + (info.map { String(format: " · %.2f AU from Earth", $0.distanceFromEarthAU) } ?? "")
        )
        .accessibilityLabel(config.displayName)
        .accessibilityValue(accessibilityValue(isEarth: isEarth, info: info))
    }

    private func accessibilityValue(isEarth: Bool, info: PlanetSkyInfo?) -> String {
        guard let info else { return isEarth ? "You are here" : "" }
        var parts = [info.visibility.label, info.lightTimeAccessibilityText]
        if info.isRetrograde { parts.append("in retrograde") }
        return parts.joined(separator: ", ")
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
