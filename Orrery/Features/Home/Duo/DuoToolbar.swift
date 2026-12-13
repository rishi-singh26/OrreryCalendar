//
//  DuoToolbar.swift
//  Orrery
//
//  `DuoScreenView`'s toolbar. Every item has a title and a symbol, which a vertical bar
//  needs (it shows the symbol; the overflow menu shows both). Items are grouped by
//  function, and when space runs out the less frequent groups overflow first.
//

#if os(iOS)
import SwiftUI
import SwiftData

@available(iOS 27.1, *)
struct DuoToolbar: ToolbarContent {
    let viewModel: ContentViewModel
    let dataController: DataController
    let modelContext: ModelContext
    let snapshot: DaySnapshot?
    let colorScheme: ColorScheme
    let showOrbits: Bool
    let showLabels: Bool
    let showSunHalo: Bool
    let autoPlayEnabled: Bool
    /// `viewModel.effectiveAnimation(reduceMotion:)`, resolved by the caller.
    let animation: Animation

    private var isPickingDate: Binding<Bool> {
        Binding(
            get: { viewModel.controlPresentationState == .datePicker },
            set: { isPresented in
                if !isPresented, viewModel.controlPresentationState == .datePicker {
                    viewModel.controlPresentationState = .none
                }
            }
        )
    }

    var body: some ToolbarContent {
        // Moving through time: the most used actions, so the last to overflow.
        ToolbarItemGroup(placement: .topBarTrailing) {
            AppButton("Today", systemImage: viewModel.todayCalendarSymbolName(dataController: dataController)) {
                viewModel.selectToday(dataController: dataController)
            }
            .disabled(!dataController.isReady || viewModel.isAlreadyOnToday(dataController: dataController))

            AppButton("Choose Date", systemImage: "calendar") {
                // Animated, so an open panel shrinks back to the timeline as the popover opens.
                withAnimation(animation) {
                    viewModel.controlPresentationState = .datePicker
                }
            }
            .disabled(!dataController.isReady)
            // Anchored to its button; stays a popover on the compact outer display too.
            .popover(isPresented: isPickingDate) {
                DatePicker(
                    "Date",
                    selection: viewModel.animatedDateBinding(dataController: dataController),
                    in: dataController.startDate...dataController.endDate,
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .labelsHidden()
                .clickHapticTick(viewModel.datePickHapticTrigger)
                .padding()
                .frame(minWidth: 320, minHeight: 320)
                .presentationCompactAdaptation(.popover)
            }

            if autoPlayEnabled {
                let isPlaying = viewModel.autoPlay.isPlaying
                AppButton(isPlaying ? "Pause Auto Play" : "Start Auto Play", systemImage: isPlaying ? "pause.fill" : "play.fill", pausesAutoPlay: false) {
                    withAnimation(animation) {
                        viewModel.toggleAutoPlay(dataController: dataController)
                    }
                }
                .disabled(!dataController.isReady)
            }
        }
        .visibilityPriority(.high)

        ToolbarSpacer(.fixed, placement: .topBarTrailing)

        // Keeping and sharing a date.
        ToolbarItemGroup(placement: .topBarTrailing) {
            AppButton(viewModel.justSaved ? "Saved" : "Save", systemImage: viewModel.justSaved ? "checkmark" : "bookmark") {
                viewModel.save(dataController: dataController, modelContext: modelContext)
            }
            .disabled(!dataController.isReady)

            AppButton("Saved Dates", systemImage: "list.bullet") {
                withAnimation(animation) {
                    viewModel.controlPresentationState = .savedItems
                }
            }

            AppButton("Share", systemImage: "square.and.arrow.up") {
                if viewModel.controlPresentationState == .planets {
                    viewModel.planetShareTrigger += 1
                } else if let snapshot {
                    viewModel.orreryShareRequest = OrreryShareRequest(
                        snapshot: snapshot, showOrbits: showOrbits, showLabels: showLabels, showSunHalo: showSunHalo, colorScheme: colorScheme
                    )
                }
            }
            .disabled(snapshot == nil)
        }

        ToolbarSpacer(.fixed, placement: .topBarTrailing)

        ToolbarItemGroup(placement: .topBarTrailing) {
            AppButton("Planets", systemImage: "globe") {
                withAnimation(animation) {
                    viewModel.controlPresentationState = .planets
                }
            }

            AppButton("Settings", systemImage: "slider.horizontal.3") {
                withAnimation(animation) {
                    viewModel.controlPresentationState = .settings
                }
            }
        }
        .visibilityPriority(.low)
    }
}
#endif
