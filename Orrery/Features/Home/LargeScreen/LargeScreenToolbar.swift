//
//  LargeScreenToolbar.swift
//  Orrery
//

import SwiftUI
import SwiftData

/// `LargeScreenView`'s toolbar. Everything it needs is passed in explicitly rather than read
/// from the environment, since `ToolbarContent` isn't a `View`.
struct LargeScreenToolbar: ToolbarContent {
    @Bindable var viewModel: ContentViewModel
    let dataController: DataController
    let modelContext: ModelContext
    let snapshot: DaySnapshot?
    /// The app theme, for the date picker popover.
    let theme: ThemeColors
    /// The large-screen palette, for the toolbar itself.
    let palette: ThemeColors
    let colorScheme: ColorScheme
    let showOrbits: Bool
    let showLabels: Bool
    let showSunHalo: Bool
    /// `viewModel.effectiveAnimation(reduceMotion:)`, resolved by the caller.
    let animation: Animation
    /// Set in narrow windows, where everything moves into one menu.
    let usesMenu: Bool
    let toggleSettings: () -> Void
    
    /// Orrery or Planets page.
    private var pageSelection: Binding<Bool> {
        Binding(
            get: { viewModel.showPlanetsView },
            set: { showPlanets in
                guard showPlanets != viewModel.showPlanetsView else { return }
                viewModel.autoPlayInteractionOccurred()
                withAnimation(animation) {
                    viewModel.showPlanetsView = showPlanets
                }
            }
        )
    }
    
    private var dateButton: some View {
        AppButton {
            viewModel.showDatePicker = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "calendar")
                Text(SelectedDateTitleText.string(from: viewModel.selectedDate))
                    .font((usesMenu ? Font.subheadline : .headline).monospaced())
            }
            .padding(.horizontal, 4)
        }
        .disabled(!dataController.isReady)
        .help("Choose a Date")
        .accessibilityLabel("Choose Date")
        .accessibilityValue(SelectedDateTitleText.string(from: viewModel.selectedDate))
        .popover(isPresented: $viewModel.showDatePicker) {
            DatePickerPopoverContent(viewModel: viewModel, dataController: dataController, theme: theme)
        }
    }
    
    private var pagePicker: some View {
        Picker("View", selection: pageSelection) {
            Text("Orrery").tag(false)
            Text("Planets").tag(true)
        }
    }
    
    // The buttons below carry titles, which menus (ours and the system's overflow menu)
    // need; in the toolbar itself only the icons show.
    
    private var todayButton: some View {
        AppButton {
            viewModel.selectToday(dataController: dataController)
        } label: {
            if #available(iOS 26.0, macOS 26.0, *) {
                Label("Today", systemImage: viewModel.todayCalendarSymbolName(dataController: dataController))
            } else {
                Label("Today", systemImage: "calendar.badge.clock")
            }
        }
        .disabled(!dataController.isReady || viewModel.isAlreadyOnToday(dataController: dataController))
        .help("Jump to Today")
    }
    
    private var saveButton: some View {
        AppButton {
            viewModel.save(dataController: dataController, modelContext: modelContext)
        } label: {
            Label {
                Text(viewModel.justSaved ? "Saved" : "Save")
            } icon: {
                Image(systemName: viewModel.justSaved ? "checkmark" : "bookmark")
                    .foregroundStyle(viewModel.justSaved ? palette.brass : palette.ink)
            }
        }
        .disabled(!dataController.isReady)
        .help(viewModel.justSaved ? "Saved" : "Save This View")
    }
    
    private var savedListButton: some View {
        AppButton("Saved Views", systemImage: "list.bullet") {
            viewModel.showSavedList.toggle()
        }
        .help("Show Saved Views")
    }
    
    private var shareButton: some View {
        AppButton("Share", systemImage: "square.and.arrow.up") {
            if viewModel.showPlanetsView {
                viewModel.planetShareTrigger += 1
            } else if let snapshot {
                viewModel.orreryShareRequest = OrreryShareRequest(
                    snapshot: snapshot, showOrbits: showOrbits, showLabels: showLabels, showSunHalo: showSunHalo, colorScheme: colorScheme
                )
            }
        }
        .disabled(snapshot == nil)
        .help(viewModel.showPlanetsView ? "Share This Planet" : "Share This View")
    }
    
    private var settingsButton: some View {
        AppButton("Settings", systemImage: "slider.horizontal.3") {
            toggleSettings()
        }
        .help("Settings")
    }
    
    var body: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            dateButton
        }
        
        if usesMenu {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    pagePicker
                        .pickerStyle(.inline)
                        .labelsHidden()
                    
                    Section {
                        AppButton(SelectedDateTitleText.string(from: viewModel.selectedDate), systemImage: "calendar") {
                            viewModel.showDatePicker = true
                        }
                        .disabled(!dataController.isReady)
                        todayButton
                    }
                    
                    Section {
                        saveButton
                        savedListButton
                        shareButton
                    }
                    
                    Section {
                        settingsButton
                    }
                } label: {
                    Label("More", systemImage: "ellipsis")
                }
                .clickHapticTick(viewModel.showPlanetsView)
            }
        } else {
            ToolbarItem(placement: .principal) {
                pagePicker
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    .clickHapticTick(viewModel.showPlanetsView)
            }
            
            ToolbarItemGroup(placement: .primaryAction) {
                todayButton
                saveButton
                
                if DeviceType.isIpad {
                    savedListButton
                        .popover(isPresented: $viewModel.showSavedList) {
                            SavedListView { date in
                                viewModel.jumpToDate(date, dataController: dataController)
                            }
                            .frame(minHeight: DeviceType.isIpad ? 450 : 360)
                            .frame(minWidth: 320, idealWidth: 360)
                        }
                } else {
                    savedListButton
                }
                
                shareButton
                    .labelStyle(.iconOnly)
                
                settingsButton
                    .popover(isPresented: $viewModel.showSettings) {
                        SettingsPanel()
                    }
            }
        }
    }
}

/// Contents of the toolbar's "Choose a Date" popover — a month/year selector plus calendar on
/// macOS, the graphical `DatePicker` on iPad.
private struct DatePickerPopoverContent: View {
    let viewModel: ContentViewModel
    let dataController: DataController
    let theme: ThemeColors
    
    var body: some View {
        VStack(spacing: 8) {
#if os (macOS)
            MonthYearSelector(
                selection: viewModel.animatedDateBinding(dataController: dataController),
                minDate: dataController.startDate,
                maxDate: dataController.endDate
            )
            
            MacCalendarView(
                selection: viewModel.animatedDateBinding(dataController: dataController),
                minDate: dataController.startDate,
                maxDate: dataController.endDate,
                today: dataController.todayDate,
                theme: theme
            )
#else
            DatePicker(
                "Date",
                selection: viewModel.animatedDateBinding(dataController: dataController),
                in: dataController.startDate...dataController.endDate,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
            .clickHapticTick(viewModel.datePickHapticTrigger)
#endif
        }
        .padding()
        .frame(minWidth: DeviceType.isIpad ? 320 : nil, minHeight: DeviceType.isIpad ? 320 : nil)
    }
}
