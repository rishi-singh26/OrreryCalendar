//
//  DateRangeSettingsSection.swift
//  Orrery
//
//  The "Date range" section of `SettingsPanel`: how far around today planet positions
//  are cached.
//

import SwiftUI

struct DateRangeSettingsSection: View {
    @Environment(DataController.self) private var dataController
    
    @AppStorage(AppStorageKeys.rangeYears) private var rangeYears = DataController.defaultRangeYears
    
    private static let rangePresets = [5, 10, 15, 20, 50, 100]
    
    var body: some View {
        Section {
            if dataController.isReady {
                Text("Cached: \(rangeDescription)")
                    .foregroundStyle(.secondary)
            }
            
            Picker(selection: rangeSelection) {
                ForEach(Self.rangePresets, id: \.self) { years in
                    Text("±\(years) years").tag(years)
                }
            } label: {
                Label("Extend range", systemImage: "minus.plus.lines.measurement.horizontal.aligned.bottom")
            }
            .disabled(dataController.isComputing)
            .settingChangeFeedback(rangeYears)
            
            if let error = dataController.lastErrorMessage {
                VStack(alignment: .leading, spacing: 6) {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(ThemeColors.errorText)
                    AppButton("Retry") {
                        applyRange(toYears: rangeYears)
                    }
                    .disabled(dataController.isComputing)
                }
            }
        } header: {
            Text("Date range")
        } footer: {
            Text("How far before and after today's date to cache planet positions for scrubbing. Larger ranges use more compute and storage.")
        }
    }
    
    private func applyRange(toYears years: Int) {
        DateRangeUpdate.start(years: years, dataController: dataController)
    }
    
    private var rangeSelection: Binding<Int> {
        Binding(
            get: { rangeYears },
            set: { newValue in
                rangeYears = newValue
                applyRange(toYears: newValue)
            }
        )
    }
    
    private var rangeDescription: String {
        guard dataController.isReady else { return "" }
        let startYear = UTCDay.calendar.component(.year, from: dataController.startDate)
        let endYear = UTCDay.calendar.component(.year, from: dataController.endDate)
        return "±\(dataController.coveredYears) years (\(startYear)–\(endYear))"
    }
}

/// Changes the cached range and reports progress and outcome through in-app notifications,
/// like the manual update check: a "Computing…" notification that stays until the work
/// finishes, then a success or error notification. The wait runs in its own task rather
/// than being tied to a view, so it completes even if Settings is dismissed meanwhile.
enum DateRangeUpdate {
    static let computingMessage = "Computing…"
    static let errorMessage = "Couldn't update the cached range. Please try again."
    
    static func successMessage(years: Int) -> String {
        "Planet positions are now cached\nfor ±\(years) years around today."
    }
    
    /// Returns the task that finishes once the notifications have been posted, or `nil`
    /// if no change was started (already that range, or another change is running).
    @discardableResult @MainActor
    static func start(
        years: Int,
        dataController: DataController,
        notifications: InAppNotificationManager? = nil
    ) -> Task<Void, Never>? {
        let notifications = notifications ?? .shared
        guard let task = dataController.setRange(toYears: years) else { return nil }
        let computingID = notifications.showNotification(message: computingMessage, type: .info)
        return Task { @MainActor in
            await task.value
            notifications.removeNotification(computingID)
            // The error also stays inline in Settings, with Retry.
            if dataController.lastErrorMessage != nil {
                notifications.showNotification(
                    message: errorMessage,
                    type: .error,
                    timing: .tenSeconds,
                    autoDismiss: true
                )
            } else {
                notifications.showNotification(
                    message: successMessage(years: years),
                    type: .success,
                    timing: .extraLong,
                    autoDismiss: true
                )
            }
        }
    }
}
