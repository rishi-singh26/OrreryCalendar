//
//  ContentView.swift
//  Orrery
//
//  Root composition (spec §5–§7): the orrery chart, Moon phase row, scrub timeline, and
//  toolbar (date picker, save, saved list, share, settings). Adapts chrome per platform
//  where noted; the core layout is shared.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    var body: some View {
        // Applied here, not on the `WindowGroup`'s content in `OrreryApp`: macOS names a
        // window's saved state after that content's type, so changing the type loses it.
        layout
            .appUpdatePrompt()
            .onboardingPrompt()
    }
    
    @ViewBuilder
    private var layout: some View {
#if os (iOS)
        if DeviceType.isIphone {
            if #available(iOS 27.1, *) {
                PhoneRootView()
            } else {
                SmallScreenView()
            }
        } else {
            LargeScreenView()
        }
#else
        LargeScreenView()
#endif
    }
}

#Preview {
    ContentView()
        .environment(DataController(modelContainer: try! ModelContainerFactory.make(inMemory: true)))
}
