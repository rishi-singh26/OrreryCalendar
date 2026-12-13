//
//  OrreryApp.swift
//  Orrery
//
//  Created by Rishi Singh on 02/09/26.
//

import SwiftUI
import SwiftData

@main
struct OrreryApp: App {
#if os(macOS)
    @NSApplicationDelegateAdaptor private var reopenDelegate: NotificationReopenDelegate
#endif
    let modelContainer: ModelContainer
    @State private var dataController: DataController
    
    init() {
        let container: ModelContainer
        do {
            container = try ModelContainerFactory.make()
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
        self.modelContainer = container
        _dataController = State(initialValue: DataController(modelContainer: container))
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(dataController)
                .inAppNotificationOverlay()
        }
        .modelContainer(modelContainer)
#if os (macOS)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .appInfo) {
                AboutMenuButton()
            }
        }
#endif
        
#if os(macOS)
        Settings {
            SettingsPanel()
                .environment(dataController)
                .inAppNotificationOverlay()
        }
        .defaultSize(width: 400, height: 700)
        .windowResizability(.contentSize)
        .windowStyle(.titleBar)
        
        Window("About Orrery", id: AboutView.windowID) {
            AboutView()
                .inAppNotificationOverlay()
        }
        .defaultSize(width: 380, height: 620)
        .windowResizability(.contentMinSize)
        
        Window("Acknowledgements", id: AcknowledgementsView.windowID) {
            AcknowledgementsView()
                .inAppNotificationOverlay()
        }
        .defaultSize(width: 380, height: 500)
        .windowResizability(.contentMinSize)
        
        // A window for each notification.
        ToastWindow()
#endif
    }
}

#if os(macOS)
/// The app menu's About item. A view, because `openWindow` is only available from one.
private struct AboutMenuButton: View {
    @Environment(\.openWindow) private var openWindow
    
    var body: some View {
        Button("About Orrery") {
            openWindow(id: AboutView.windowID)
        }
    }
}
#endif
