//
//  SettingsPanel.swift
//  Orrery
//
//  Settings content (spec §6). Presentation (sheet/popover/ornament) is handled by
//  `orrerySettingsPresentation(isPresented:)` below, adapting per platform.
//

import SwiftUI

struct SettingsPanel: View {
    @State private var foundUpdate: AppUpdate?
    
    var body: some View {
        Form {
            DisplaySettingsSection()
            AutoPlaySettingsSection()
            ScrubberSettingsSection()
            DateRangeSettingsSection()
            UpdateSettingsSection(foundUpdate: $foundUpdate)
#if os(iOS)
            AppIconSettingsSection()
#endif
            AboutSettingsSection()
#if DEBUG
            DeveloperSettingsSection()
#endif
        }
        .formStyle(.grouped)
        .frame(minHeight: DeviceType.isIpad ? 450 : 360)
        .frame(minWidth: 350, idealWidth: 400)
        .scrollIndicators(.hidden)
        // Presented from here rather than by `appUpdatePrompt()`, which sits below the iPad
        // popover and doesn't exist in the macOS Settings window.
        .manualUpdateSheet($foundUpdate)
    }
}
