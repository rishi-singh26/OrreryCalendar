//
//  SavedListView.swift
//  Orrery
//
//  Saved dates list (spec §7): most recent first, swipe-to-delete, per-row share via
//  the same `OrreryShareRequest` and preview sheet as the current date. Tapping a row
//  jumps the main timeline to that date.
//

import SwiftUI
import SwiftData

struct SavedListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(DataController.self) private var dataController
    @Query(sort: \SavedSnapshot.date, order: .reverse) private var savedSnapshots: [SavedSnapshot]
    
    @AppStorage(AppStorageKeys.showOrbits) private var showOrbits = true
    @AppStorage(AppStorageKeys.showLabels) private var showLabels = true
    @AppStorage(AppStorageKeys.showSunHalo) private var showSunHalo = true
    
    /// Jumps the main timeline to `Date` and dismisses this list.
    let onJumpToDate: (Date) -> Void
    
    /// Presented from here rather than by the screen view, which may already be
    /// presenting this list.
    @State private var shareRequest: OrreryShareRequest?
    
    var body: some View {
        ThemeReader { theme, colorScheme in
            List {
                if savedSnapshots.isEmpty {
                    ContentUnavailableView(
                        "No saved dates",
                        systemImage: "bookmark",
                        description: Text("Save a date from the main view to see it here.")
                    )
                    .listRowSeparator(.hidden)
                    .iOS18ListRowBackground()
                } else {
                    ForEach(savedSnapshots) { entry in
                        row(for: entry, theme: theme, colorScheme: colorScheme)
                    }
                }
            }
            .sheet(item: $shareRequest) { ShareCardSheet(request: $0) }
        }
    }
    
    private func row(for entry: SavedSnapshot, theme: ThemeColors, colorScheme: ColorScheme) -> some View {
        // The main view can only show days inside the cached range; jumping to anything
        // else would silently clamp to a different date.
        let isInCachedRange = dataController.isReady
        && dataController.clampedDate(entry.date) == UTCDay.midnight(of: entry.date)
        return AppButton {
            onJumpToDate(entry.date)
            dismiss()
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    Circle().fill(theme.moonDark)
                    MoonPhaseShape(fraction: entry.moonPhaseDeg / 360)
                        .fill(theme.ink)
                }
                .frame(width: 32, height: 32)
                .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.date.formatted(.dateTime.year().month(.wide).day()))
                        .foregroundStyle(theme.ink)
                    Text("Saved \(entry.savedAt.formatted(.relative(presentation: .named)))")
                        .font(.footnote)
                        .foregroundStyle(theme.muted)
                }
                
                Spacer()
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isInCachedRange)
        .opacity(isInCachedRange ? 1 : 0.5)
        .contextMenu(menuItems: {
            AppButton("Share", systemImage: "square.and.arrow.up") {
                share(entry, colorScheme: colorScheme)
            }
            
            Divider()
            
            AppButton(role: .destructive) {
                modelContext.delete(entry)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        })
#if os(iOS)
        .swipeActions(edge: .trailing) {
            AppButton(role: .destructive) {
                modelContext.delete(entry)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading) {
            AppButton("Share", systemImage: "square.and.arrow.up") {
                share(entry, colorScheme: colorScheme)
            }
            .labelStyle(.iconOnly)
            .tint(theme.brassDim)
        }
#endif
    }
    
    private func share(_ entry: SavedSnapshot, colorScheme: ColorScheme) {
        shareRequest = OrreryShareRequest(
            snapshot: entry.daySnapshot, showOrbits: showOrbits, showLabels: showLabels, showSunHalo: showSunHalo, colorScheme: colorScheme
        )
    }
}
