//
//  DisplaySettingsSection.swift
//  Orrery
//
//  The "Display" section of `SettingsPanel`: what the chart shows, and the appearance.
//

import SwiftUI

struct DisplaySettingsSection: View {
    @AppStorage(AppStorageKeys.showOrbits) private var showOrbits = true
    @AppStorage(AppStorageKeys.showLabels) private var showLabels = true
    @AppStorage(AppStorageKeys.showSunHalo) private var showSunHalo = true
    @AppStorage(AppStorageKeys.showMoonSizeScrubber) private var showMoonSizeScrubber = true
    @AppStorage(AppStorageKeys.appearanceMode) private var appearanceMode: AppearanceMode = .system
    
    var body: some View {
        Section("Display") {
            Toggle(isOn: $showOrbits) {
                Label("Show Orbits", systemImage: "circle.circle")
            }
            .settingChangeFeedback(showOrbits)
            Toggle(isOn: $showLabels) {
                Label("Planet Labels", systemImage: "circle")
            }
            .settingChangeFeedback(showLabels)
            Toggle(isOn: $showSunHalo) {
                Label("Sun Halo", systemImage: "sun.max.circle")
            }
            .settingChangeFeedback(showSunHalo)
            // Only the iPhone layouts have the Moon size control.
            if DeviceType.isIphone {
                Toggle(isOn: $showMoonSizeScrubber) {
                    Label("Moon Size Control", systemImage: "moonphase.first.quarter")
                }
                .settingChangeFeedback(showMoonSizeScrubber)
            }
            Picker(selection: $appearanceMode) {
                Label("System", systemImage: "iphone.gen2").tag(AppearanceMode.system)
                Label("Light", systemImage: "sun.max").tag(AppearanceMode.light)
                Label("Dark", systemImage: "moon.stars").tag(AppearanceMode.dark)
            } label: {
                Label {
                    Text("Appearance")
                } icon: {
                    AppearanceIconView(size: DeviceType.isMac ? 12 : 22, tint: DeviceType.isMac ? nil : .accentColor)
                        .foregroundStyle(.primary)
                }
            }
            .settingChangeFeedback(appearanceMode)
        }
        .tint(.accentColor)
    }
}
