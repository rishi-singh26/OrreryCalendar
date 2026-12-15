//
//  PlanetDetailView.swift
//  Orrery
//
//  Created by Rishi Singh on 15/09/26.
//

import SwiftUI
import SwiftData

struct PlanetDetailView: View {
    @Binding var selectedDate: Date
    let theme: ThemeColors
    /// Called when the panel's close button is tapped. The caller owns dismissal (and any
    /// animation around it), since this view has no access to the presentation state that
    /// controls whether it's shown at all.
    let onClose: () -> Void
    /// Share of the height the 3D model takes in a tall layout. `nil` keeps the fixed
    /// 400pt, which is too much for a short display such as iPhone Duo's outer one.
    private let modelHeightFraction: CGFloat?
    /// Set when drawn on glass: the measurement rows get no background, so it shows
    /// through, and fixed side margins, which the list otherwise drops beside a toolbar.
    private let isOnGlass: Bool
    /// Off where a toolbar already has a Share button, which bumps `shareTrigger` instead.
    private let showsShareButton: Bool
    private let shareTrigger: Int
    
    @Environment(DataController.self) private var dataController
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var isPlaying: Bool = true
    @State private var resetTrigger: Int = 0
    @State private var pose = PlanetModelPose()
    @State private var shareRequest: PlanetShareRequest?
    @AppStorage(AppStorageKeys.selectedPlanetIndex) private var selectedPlanetIndex: Int = 2
    @State private var tabs: [GlassSegmentedControl.Tab] = PlanetConfig.all.map { .init(title: $0.displayName) }
    
    init(selectedDate: Binding<Date>, theme: ThemeColors, onClose: @escaping () -> Void, modelHeightFraction: CGFloat? = nil, isOnGlass: Bool = false, showsShareButton: Bool = true, shareTrigger: Int = 0) {
        self.modelHeightFraction = modelHeightFraction
        self.isOnGlass = isOnGlass
        self.showsShareButton = showsShareButton
        self.shareTrigger = shareTrigger
        self._selectedDate = selectedDate
        self.theme = theme
        self.onClose = onClose
    }
    
    private var selectedPlanet: PlanetConfig {
        PlanetConfig.all[max(min(selectedPlanetIndex, PlanetConfig.all.count - 1), 0)]
    }
    
    private var planetName: String {
        selectedPlanet.displayName
    }
    
    private var measurements: [PlanetMeasurement] {
        PlanetMeasurementsProvider.measurements(for: selectedPlanet, on: selectedDate)
    }
    
    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width > proxy.size.height
            let layout: AnyLayout = isWide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            
            layout {
                USDZRenderView(name: planetName, isPlaying: isPlaying, resetTrigger: resetTrigger, pose: pose)
                    .frame(height: isWide ? nil : modelHeightFraction.map { proxy.size.height * $0 } ?? 400)
                
                Divider()
                    .padding(.horizontal, isWide ? nil : 10)
                
                VStack {
                    
                    BuildList()
                        .safeAreaPadding(.top, isWide ? 60 : nil)
                    
                    GlassSegmentedControl(
                        config: .init(tint: .accentColor),
                        selection: $selectedPlanetIndex,
                        tabs: $tabs
                    )
                    .padding(.vertical, 5)
                    
                    ScrubTimelineView(
                        selectedDate: $selectedDate,
                        minDate: dataController.startDate,
                        maxDate: dataController.endDate,
                        theme: theme,
                        animatesTicks: false
                    )
                    .padding(.bottom, 5)
                }
            }
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [
                        colorScheme == .dark
                        ? .orange.mix(with: .black, by: 0.4).opacity(0.4)
                        : .orange.mix(with: .gray, by: 0.3).opacity(0.6),
                        .clear
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 80)
            }
            .overlay(alignment: .topLeading) {
                let font: Font = DeviceType.isIphone ? .subheadline : .title
                HStack {
                    // Shrinks rather than wraps: the buttons leave little room on a narrow iPhone.
                    SelectedDateTitleText(date: selectedDate, font: font.bold().monospaced())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    
                    Spacer()
                    
                    // One capsule, like the controls bar's buttons.
                    HStack(spacing: 20) {
                        if showsShareButton {
                            AppButton {
                                share()
                            } label: {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.title2)
                            }
                            .disabled(!dataController.isReady)
                            .help("Share This Planet")
                            .accessibilityLabel("Share")
                        }
                        
                        AppButton {
                            resetTrigger += 1
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.title2)
                        }
                        .help("Reset Position")
                        .accessibilityLabel("Reset")
                        
                        AppButton {
                            isPlaying.toggle()
                        } label: {
                            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                .font(.title2)
                        }
                        .accessibilityLabel(isPlaying ? "Pause" : "Play")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.primary)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .glassOrSurface(glass: .interactive, in: .capsule)
                    
                    GlassButton(systemName: "xmark", size: 45) {
                        onClose()
                    }
                    .help("Close")
                    .accessibilityLabel("Close")
                }
                .padding()
            }
        }
        .onChange(of: shareTrigger) { _, _ in share() }
        .sheet(item: $shareRequest) { ShareCardSheet(request: $0) }
    }
    
    private func share() {
        shareRequest = PlanetShareRequest(
            planet: selectedPlanet,
            date: selectedDate,
            value: dataController.snapshot(for: selectedDate)?.planetValue(named: selectedPlanet.name),
            colorScheme: colorScheme,
            pose: pose
        )
    }
    
    @ViewBuilder
    private func BuildList() -> some View {
        let font: Font = DeviceType.isMac ? .body : .caption
        List(measurements) { measurement in
            HStack {
                Text(measurement.label)
                    .font(font.monospaced())
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(measurement.value)
                    .font(font.monospaced())
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
            }
            .padding(.vertical, DeviceType.isMac ? 5 : 0)
            .iOS18ListRowClearBackground()
            .listRowBackground(isOnGlass ? Color.clear : nil)
            .listRowInsets(isOnGlass ? EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16) : nil)
            .insetSeparatorTrailing(isOnGlass)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }
}

private extension View {
    /// Ends the row's separator with its content, rather than at the list's trailing edge,
    /// so it's inset the same on both sides.
    @ViewBuilder
    func insetSeparatorTrailing(_ isInset: Bool) -> some View {
        if isInset {
            alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] }
        } else {
            self
        }
    }
}

#Preview {
    ContentView()
        .environment(DataController(modelContainer: try! ModelContainerFactory.make(inMemory: true)))
}
