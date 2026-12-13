//
//  PolaroidShareView.swift
//  Orrery
//
//  Pure render target for sharing (spec §7): the orrery chart, Sun, planets, orbit
//  rings (if enabled), and both Moon phase discs with labels — no buttons, no settings
//  chrome, no scrub timeline. The polaroid frame itself (cream border, dark caption) is
//  fixed regardless of app theme; the chart content inside follows the current
//  orbit/label toggle state and color scheme, per spec.
//

import SwiftUI

struct PolaroidShareView: View {
    let snapshot: DaySnapshot
    let showOrbits: Bool
    let showLabels: Bool
    let showSunHalo: Bool
    let colorScheme: ColorScheme

    private var theme: ThemeColors { colorScheme == .dark ? .dark : .light }

    /// Corner radius of the mesh-gradient panel behind the chart.
    private let panelCornerRadius: CGFloat = 20
    /// Space between that panel and the outer polaroid edge.
    private let outerPadding: CGFloat = 24
    /// The outer edge's radius, kept concentric with `panelCornerRadius` — offset by
    /// exactly the padding between them so both corners share the same center.
    private var outerCornerRadius: CGFloat { panelCornerRadius + outerPadding - 6 }

    var body: some View {
        VStack(spacing: 18) {
            OrreryView(snapshot: snapshot, showOrbits: showOrbits, showLabels: showLabels, showSunHalo: showSunHalo, theme: theme)
                .frame(width: 320, height: 320)
                .background(
                    // `BackgroundView` reads colorScheme from the environment, which
                    // `ImageRenderer` won't otherwise supply for an off-screen render —
                    // forced explicitly to the same `colorScheme` `theme` is derived from.
                    BackgroundView()
                        .environment(\.colorScheme, colorScheme)
                        .clipShape(RoundedRectangle(cornerRadius: panelCornerRadius, style: .continuous))
                )

            MoonPhaseRow(moonPhaseDeg: snapshot.moonPhaseDeg, theme: theme)

            SelectedDateTitleText(date: snapshot.date)
        }
        .padding(outerPadding)
        .padding(.bottom, 8)
        .background(ThemeColors.polaroidFrame) // fixed cream polaroid frame
        // .clipShape(RoundedRectangle(cornerRadius: outerCornerRadius, style: .continuous))
    }
}

/// The polaroid for one date, as `ShareCardSheet` draws it. The same request backs both
/// "share the currently viewed date" and "share a saved list entry" — spec §7's explicit
/// requirement that both flows share one render path.
struct OrreryShareRequest: ShareCardRequest {
    let id = UUID()
    let snapshot: DaySnapshot
    let showOrbits: Bool
    let showLabels: Bool
    let showSunHalo: Bool
    let colorScheme: ColorScheme

    var title: String {
        SelectedDateTitleText.string(from: snapshot.date)
    }

    var fileName: String {
        "OrreryCalendar-\(Self.fileNameDateFormatter.string(from: snapshot.date))"
    }

    /// Renders `PolaroidShareView` off-screen.
    func render() async -> CGImage? {
        let content = PolaroidShareView(
            snapshot: snapshot, showOrbits: showOrbits, showLabels: showLabels, showSunHalo: showSunHalo, colorScheme: colorScheme
        )
        let renderer = ImageRenderer(content: content)
        renderer.scale = ShareCard.scale
        return renderer.cgImage
    }

    /// `yyyy-MM-dd`, fixed to UTC/POSIX like `SelectedDateTitleText`'s formatter — a
    /// sortable, filesystem-safe stand-in for that one's display format (which contains
    /// commas and spaces).
    private static let fileNameDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()
}
