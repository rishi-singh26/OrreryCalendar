//
//  ScrubberSettingsSection.swift
//  Orrery
//
//  The "Scrubber" section of `SettingsPanel`.
//

import SwiftUI
#if os(iOS)
import CoreHaptics
#endif

struct ScrubberSettingsSection: View {
    @AppStorage(AppStorageKeys.boundaryTickFrequency) private var boundaryTickFrequency: BoundaryTickFrequency = .defaultFrequency
    @AppStorage(AppStorageKeys.hapticsEnabled) private var hapticsEnabled = true
    
    /// Some iPads have no haptic engine. macOS has no public capability check, so the
    /// toggle stays (the trackpad is the haptic source there).
    private var supportsHaptics: Bool {
#if os(iOS)
        CHHapticEngine.capabilitiesForHardware().supportsHaptics
#else
        true
#endif
    }
    
    var body: some View {
        Section {
            Picker(selection: $boundaryTickFrequency) {
                ForEach(BoundaryTickFrequency.allCases) { frequency in
                    Text(frequency.label).tag(frequency)
                }
            } label: {
                Label("Boundary Ticks", systemImage: "lines.measurement.horizontal.aligned.bottom")
            }
            .settingChangeFeedback(boundaryTickFrequency)
            
            if supportsHaptics {
                Toggle(isOn: $hapticsEnabled) {
                    Label("Haptic Feedback", systemImage: "lightspectrum.horizontal")
                }
                .settingChangeFeedback(hapticsEnabled)
            }
        } header: {
            Text("Scrubber")
        } footer: {
            if supportsHaptics {
                Text("Vibration feedback when scrubbing dates, tapping buttons, switching tabs and swiping app icons.")
            }
        }
        .tint(.accentColor)
    }
}
