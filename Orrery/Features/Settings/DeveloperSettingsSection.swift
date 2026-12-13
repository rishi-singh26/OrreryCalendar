//
//  DeveloperSettingsSection.swift
//  Orrery
//
//  The "Developer" section of `SettingsPanel`, in debug builds only.
//

#if DEBUG
import SwiftUI

struct DeveloperSettingsSection: View {
    @State private var showNotificationTest = false
    
    var body: some View {
        Section {
            Button("Notification Test") {
                showNotificationTest = true
            }
            .sheet(isPresented: $showNotificationTest) {
                NotificationTestView()
            }

            AppButton("Reset Onboarding") {
                OnboardingController.shared.reset()
            }
        } header: {
            Text("Developer")
        } footer: {
            Text("Launch sample in-app notifications and toasts. Reset Onboarding shows the Welcome sheet again, once any open sheet or popover is closed.")
        }
    }
}
#endif
