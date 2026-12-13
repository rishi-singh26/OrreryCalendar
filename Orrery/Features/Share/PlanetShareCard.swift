//
//  PlanetShareCard.swift
//  Orrery
//
//  The share card for one planet, following the web app's `planetCard`: a cream frame
//  around the planet's model as posed on screen, with the day's measurements underneath.
//  It's previewed and shared in `ShareCardSheet`.
//

import SwiftUI
import simd

/// Everything on the card, frozen at the moment Share is tapped: the model keeps spinning
/// behind the sheet.
struct PlanetShareRequest: ShareCardRequest {
    let id = UUID()
    let planet: PlanetConfig
    let date: Date
    /// The planet in that date's cached snapshot, if there is one.
    let value: PlanetValue?
    let colorScheme: ColorScheme
    let orientation: simd_quatf
    let userScale: Float
    
    init(planet: PlanetConfig, date: Date, value: PlanetValue?, colorScheme: ColorScheme, pose: PlanetModelPose) {
        self.planet = planet
        self.date = date
        self.value = value
        self.colorScheme = colorScheme
        orientation = pose.orientation
        userScale = pose.userScale
    }
    
    var title: String {
        "\(planet.displayName), \(SelectedDateTitleText.string(from: date))"
    }
    
    /// e.g. `Orrery-Saturn-2026-12-13`.
    var fileName: String {
        "Orrery-\(planet.displayName)-\(date.formatted(.iso8601.year().month().day()))"
    }
    
    func render() async -> CGImage? {
        await PlanetShareCardView.render(self)
    }
}

/// Pure render target for `ImageRenderer`. Sizes are half the web card's, and it's
/// rendered at `ShareCard.scale`.
struct PlanetShareCardView: View {
    let request: PlanetShareRequest
    /// `nil` if the model couldn't be drawn, which shows a plain disc instead.
    let model: CGImage?
    
    private static let side: CGFloat = 460
    private static let margin: CGFloat = 20
    /// The space below the planet's name.
    private static let modelTop: CGFloat = 85
    private static let modelSize = CGSize(width: side, height: side - modelTop - 10)
    private static let ink = Color(hex: 0x20140B)
    private static let secondaryInk = Color(hex: 0x6A5242)
    
    private var theme: ThemeColors { request.colorScheme == .dark ? .largeScreenDark : .largeScreenLight }
    
    /// Renders the model, then the whole card.
    static func render(_ request: PlanetShareRequest) async -> CGImage? {
        let model = try? await PlanetModelRenderer.image(
            named: request.planet.displayName,
            orientation: request.orientation,
            userScale: request.userScale,
            width: Int(modelSize.width * ShareCard.scale),
            height: Int(modelSize.height * ShareCard.scale)
        )
        guard !Task.isCancelled else { return nil }
        let renderer = ImageRenderer(content: PlanetShareCardView(request: request, model: model))
        renderer.scale = ShareCard.scale
        return renderer.cgImage
    }
    
    var body: some View {
        VStack(spacing: 0) {
            portrait
                .padding(.bottom, 12)
            
            ForEach(PlanetMeasurementsProvider.detailedMeasurements(for: request.planet, on: request.date, value: request.value)) { row in
                HStack(spacing: 12) {
                    Text(row.label)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(Self.secondaryInk)
                    Spacer(minLength: 0)
                    Text(row.value)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Self.ink)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(height: 23)
                .overlay(alignment: .bottom) { Color(hex: 0x46280F, opacity: 0.13).frame(height: 0.5) }
            }
            
            HStack(alignment: .firstTextBaseline) {
                Text(SelectedDateTitleText.string(from: request.date))
                    .font(.system(size: 18, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Self.ink)
                Spacer()
                Text("Orrery")
                    .font(.system(size: 15))
                    .foregroundStyle(Self.secondaryInk)
            }
            .padding(.top, 20)
        }
        .frame(width: Self.side)
        .padding(Self.margin)
        .background(ThemeColors.polaroidFrame)
        // `ImageRenderer` won't otherwise supply it for an off-screen render.
        .environment(\.colorScheme, request.colorScheme)
    }
    
    private var portrait: some View {
        ZStack(alignment: .topLeading) {
            BackgroundView()
            
            Group {
                if let model {
                    Image(decorative: model, scale: ShareCard.scale)
                } else {
                    Circle()
                        .fill(LargeScreenStyle.planetColor(request.planet.name).gradient)
                        .padding(60)
                }
            }
            .frame(width: Self.modelSize.width, height: Self.modelSize.height)
            .offset(y: Self.modelTop)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(request.planet.tagline.uppercased())
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(theme.muted)
                Text(request.planet.displayName)
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(theme.ink)
            }
            .padding(.leading, 24)
            .padding(.top, 20)
        }
        .frame(width: Self.side, height: Self.side)
        .clipShape(.rect(cornerRadius: 8))
    }
}
