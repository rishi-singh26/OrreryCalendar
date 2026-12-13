//
//  UpdateSettingsSection.swift
//  Orrery
//
//  The "Updates" section of `SettingsPanel`: the automatic check toggle and the manual
//  check, which reports its progress and outcome through in-app notifications.
//

import SwiftUI

struct UpdateSettingsSection: View {
    /// Set when a manual check finds a newer version. Owned by the caller, which presents
    /// it with `manualUpdateSheet(_:)`.
    @Binding var foundUpdate: AppUpdate?
    
    @AppStorage(AppStorageKeys.autoUpdateCheck) private var autoUpdateCheck = true
    
    @State private var isCheckingForUpdate = false
    
    var body: some View {
        Section {
            Toggle(isOn: $autoUpdateCheck) {
                Label("Check Automatically", systemImage: "clock.arrow.circlepath")
            }
            .settingChangeFeedback(autoUpdateCheck)
            
            AppButton(action: checkForUpdate) {
                Label("Check for Updates", systemImage: "arrow.2.circlepath")
            }
            .disabled(isCheckingForUpdate)
#if os(macOS)
            // `.link` always draws in the system link color, ignoring the app's accent.
            .buttonStyle(.borderless)
            .pointerStyle(.link)
#endif
        } header: {
            Text("Updates")
        } footer: {
            Text("Checking asks Apple for the latest version on the App Store. You have version \(AppUpdateController.shared.currentVersion ?? "unknown").")
        }
        .tint(.accentColor)
    }
    
    private func checkForUpdate() {
        guard !isCheckingForUpdate else { return }
        isCheckingForUpdate = true
        // Stays until the result replaces it.
        let checkingID = InAppNotificationManager.shared.showNotification(
            message: "Checking for updates…",
            type: .info
        )
        Task { @MainActor in
            defer {
                isCheckingForUpdate = false
                InAppNotificationManager.shared.removeNotification(checkingID)
            }
            do {
                // Artificial delay, so "Checking…" stays long enough to be read.
                try await Task.sleep(for: .seconds(1.5))
                switch try await AppUpdateController.shared.check() {
                case .updateAvailable(let update):
                    foundUpdate = update
                case .upToDate:
                    showUpdateStatus("No newer version is available for this device.", type: .success)
                case .notListed:
                    showUpdateStatus("No App Store listing was found.", type: .warning)
                }
            } catch {
                showUpdateStatus("Couldn't check for updates. Please try again.", type: .error)
            }
        }
    }
    
    private func showUpdateStatus(_ message: String, type: NotificationType) {
        InAppNotificationManager.shared.showNotification(
            message: message,
            type: type,
            timing: .tenSeconds,
            autoDismiss: true
        )
    }
}

extension View {
    /// The sheet for an update found by a manual check. Apply to the whole form rather than
    /// the section: a row that has scrolled out of view may not present it.
    func manualUpdateSheet(_ foundUpdate: Binding<AppUpdate?>) -> some View {
        sheet(item: Binding(
            get: { foundUpdate.wrappedValue },
            set: { newValue in
                if newValue == nil, let update = foundUpdate.wrappedValue {
                    AppUpdateController.shared.dismiss(update)
                }
                foundUpdate.wrappedValue = newValue
            }
        )) { update in
            AppUpdateView(update: update)
        }
    }
}
