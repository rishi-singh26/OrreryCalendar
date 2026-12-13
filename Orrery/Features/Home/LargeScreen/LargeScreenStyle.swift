//
//  LargeScreenStyle.swift
//  Orrery
//
//  Colors and shared chrome for the large-screen (iPad and Mac) design. The iPhone
//  layouts keep `ThemeColors.light`/`.dark`.
//

import SwiftUI

extension ThemeColors {
    static let largeScreenLight = ThemeColors(
        background: Color(hex: 0xF8DDC2),
        ink: Color(hex: 0x20140B),
        muted: Color(hex: 0x4F3B2C),
        hairline: Color(hex: 0x46280F, opacity: 0.13),
        brass: Color(hex: 0xEA580C),
        brassDim: Color(hex: 0xC2410C),
        moonDark: Color(hex: 0x2A1E14),
        tickMajor: Color(hex: 0x6A5242),
        tickMinor: Color(hex: 0x6A5242, opacity: 0.55),
        tickLabel: Color(hex: 0x6A5242),
        orrery: OrreryPalette(
            orbitStroke: Color(hex: 0x321C0C),
            orbitOpacity: 0.30,
            planet: Color(hex: 0x2A1B10),
            saturnBody: Color(hex: 0xEA580C),
            sunHalo: Color(hex: 0xF26B2A),
            sunHaloOpacity: 0.18
        )
    )
    
    static let largeScreenDark = ThemeColors(
        background: Color(hex: 0x140C06),
        ink: Color(hex: 0xFBF2E8),
        muted: Color(hex: 0xE0CFBF),
        hairline: Color(hex: 0xFFE8D2, opacity: 0.12),
        brass: Color(hex: 0xF26B2A),
        brassDim: Color(hex: 0xFB8A4F),
        moonDark: Color(hex: 0x0E0904),
        tickMajor: Color(hex: 0xBCA692),
        tickMinor: Color(hex: 0xBCA692, opacity: 0.55),
        tickLabel: Color(hex: 0xBCA692),
        orrery: OrreryPalette(
            orbitStroke: Color(hex: 0xFFDEBE),
            orbitOpacity: 0.28,
            planet: Color(hex: 0xF5EADF),
            saturnBody: Color(hex: 0xF26B2A),
            sunHalo: Color(hex: 0xF26B2A),
            sunHaloOpacity: 0.18
        )
    )
}

enum LargeScreenStyle {
    static let cardCornerRadius: CGFloat = 28
    
    /// Gap between the cards, the planet picker and the timeline bar.
    static func spacing(isCompact: Bool) -> CGFloat { isCompact ? 8 : 16 }
    
    /// Fill behind buttons and tiles that sit on a card.
    static func chip(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color(hex: 0xFFECDA, opacity: 0.10) : Color(hex: 0xFFF8F0, opacity: 0.72)
    }
    
    /// Dot shown beside each planet in the positions list.
    static func planetColor(_ name: String) -> Color {
        switch name {
        case "mercury": Color(hex: 0xA39A92)
        case "venus": Color(hex: 0xEED6A6)
        case "earth": Color(hex: 0x3D7FC1)
        case "mars": Color(hex: 0xE07A4F)
        case "jupiter": Color(hex: 0xE2BD92)
        case "saturn": Color(hex: 0xEBD3A0)
        case "uranus": Color(hex: 0xB5E3E8)
        default: Color(hex: 0x6E8FE8)
        }
    }
}

/// Small spaced capitals above a section, e.g. "MOON".
struct LargeScreenSectionLabel: View {
    let text: String
    let theme: ThemeColors
    
    var body: some View {
        Text(text)
            .font(.caption.monospaced())
            .textCase(.uppercase)
            .kerning(1.2)
            .foregroundStyle(theme.muted)
    }
}

/// The round and capsule glass buttons on the large screen's cards and timeline bar.
struct LargeScreenButtonStyle: ButtonStyle {
    let theme: ThemeColors
    var isProminent = false
    
    @Environment(\.isEnabled) private var isEnabled
    
    /// Fill for the prominent button before iOS 26/macOS 26, where the surface behind
    /// it can't be tinted.
    private var fallbackFill: Color {
        if #available(iOS 26.0, macOS 26.0, *) { return .clear }
        return isProminent ? theme.brass : .clear
    }
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(isProminent ? Color.white : theme.ink)
            .padding(.horizontal, 14)
            .frame(minWidth: 40, minHeight: 40)
            .background(fallbackFill, in: .capsule)
            .contentShape(.capsule)
            .glassOrSurface(glass: isProminent ? .tintedInteractive(theme.brass) : .interactive, in: .capsule)
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

extension View {
    /// The glass card the sidebar and the Planets page are drawn on.
    func largeScreenCard() -> some View {
        clipShape(.rect(cornerRadius: LargeScreenStyle.cardCornerRadius))
            .glassOrSurface(in: .rect(cornerRadius: LargeScreenStyle.cardCornerRadius))
    }
}
