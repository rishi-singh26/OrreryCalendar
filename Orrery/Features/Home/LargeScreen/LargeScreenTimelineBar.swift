//
//  LargeScreenTimelineBar.swift
//  Orrery
//

import SwiftUI

/// The bar along the bottom of `LargeScreenView`: Auto Play, the scrub timeline and Today.
struct LargeScreenTimelineBar: View {
    @Environment(DataController.self) private var dataController
    @AppStorage(AppStorageKeys.autoPlayRate) private var autoPlayRate: AutoPlayRate = AutoPlayRate.defaultRate
    
    let viewModel: ContentViewModel
    /// The date the timeline scrubs: the main selection, or the Planets page's own date
    /// when "Sync Planet Detail Date" is off.
    @Binding var date: Date
    /// Moves to a date picked with the Today button.
    let jump: (Date) -> Void
    let showsPlayButton: Bool
    let hasData: Bool
    let isCompact: Bool
    let theme: ThemeColors
    let animation: Animation
    
    private var isOnToday: Bool {
        UTCDay.midnight(of: date) == dataController.clampedDate(dataController.todayDate)
    }
    
    var body: some View {
        HStack(spacing: 8) {
            if showsPlayButton {
                playButton
            }
            
            if showsPlayButton && !isCompact {
                speedMenu
            }
            
            // Kept mounted only once there's data, so the timeline's one-shot initial
            // positioning sees the cached range's final bounds.
            if hasData {
                DateScrubTimeline(
                    selectedDate: $date,
                    minDate: dataController.startDate,
                    maxDate: dataController.endDate,
                    theme: theme
                )
            } else {
                Color.clear.frame(height: 64)
            }
            
            if !isCompact {
                AppButton("Today") {
                    jump(dataController.todayDate)
                }
                .buttonStyle(LargeScreenButtonStyle(theme: theme))
                .disabled(!dataController.isReady || isOnToday)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .glassOrSurface(glass: .tinted(ThemeColors.controlsBarTint), in: .capsule)
    }
    
    private var playButton: some View {
        let isPlaying = viewModel.autoPlay.isPlaying
        
        return AppButton(pausesAutoPlay: false) {
            withAnimation(animation) {
                viewModel.toggleAutoPlay(dataController: dataController)
            }
        } label: {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(LargeScreenButtonStyle(theme: theme, isProminent: true))
        .disabled(!dataController.isReady)
        .help(isPlaying ? "Pause Auto Play" : "Start Auto Play")
        .accessibilityLabel("Auto play")
        .accessibilityValue(isPlaying ? "Playing" : "Paused")
    }
    
    private var speedMenu: some View {
        Menu {
            Picker("Speed", selection: $autoPlayRate) {
                ForEach(AutoPlayRate.allCases) { rate in
                    Text(rate.label).tag(rate)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Text(autoPlayRate.label)
                .font(.caption.monospaced())
        }
        .menuStyle(.button)
        .buttonStyle(LargeScreenButtonStyle(theme: theme))
        .fixedSize()
        .help("Auto Play Speed")
        .accessibilityLabel("Auto play speed")
        .accessibilityValue(autoPlayRate.label)
    }
}
