//
//  PlanetShareCardTests.swift
//  OrreryTests
//

import Testing
import Foundation
import SwiftUI
@testable import Orrery

/// Coverage for the planet share card: its rows, the off-screen model render and the PNG.
@MainActor
struct PlanetShareCardTests {
    
    private let date = UTCDay.todayAsUTCMidnight()
    
    @Test func detailedRowsFollowTheDistanceFromTheSun() throws {
        let saturn = try #require(PlanetConfig.config(named: "saturn"))
        let value = PlanetValue(name: "saturn", distanceAU: 10, angleDeg: 12.34)
        let rows = PlanetMeasurementsProvider.detailedMeasurements(for: saturn, on: date, value: value)
        
        let sun = try #require(rows.firstIndex { $0.id == "distance-sun" })
        #expect(rows[(sun + 1)...(sun + 3)].map(\.id) == ["longitude", "light-time", "radius"])
        #expect(rows[sun + 1].value == "12.3°")
        #expect(rows[sun + 2].value == "83.2 min")
        #expect(rows.count == PlanetMeasurementsProvider.measurements(for: saturn, on: date).count + 3)
    }
    
    @Test func rowsNeedingASnapshotAreLeftOutWithoutOne() throws {
        let saturn = try #require(PlanetConfig.config(named: "saturn"))
        let ids = PlanetMeasurementsProvider.detailedMeasurements(for: saturn, on: date, value: nil).map(\.id)
        #expect(ids.contains("radius"))
        #expect(!ids.contains("longitude") && !ids.contains("light-time"))
    }
    
    @Test(arguments: PlanetConfig.all.map(\.name))
    func modelRendersOnATransparentBackground(name: String) async throws {
        let planet = try #require(PlanetConfig.config(named: name))
        let image = try await PlanetModelRenderer.image(
            named: planet.displayName, orientation: PlanetModelPose().orientation, userScale: 1, width: 600, height: 480
        )
        #expect(image.width == 600 && image.height == 480)
        #expect(alpha(of: image, x: 0, y: 0) == 0)
        #expect(alpha(of: image, x: 599, y: 479) == 0)
        #expect(alpha(of: image, x: 300, y: 240) == 255)
    }
    
    @Test(arguments: [("saturn", ColorScheme.light), ("earth", ColorScheme.dark)])
    func cardIsAPNGAtThreeTimesItsWidth(name: String, colorScheme: ColorScheme) async throws {
        let planet = try #require(PlanetConfig.config(named: name))
        let request = PlanetShareRequest(
            planet: planet,
            date: date,
            value: PlanetValue(name: name, distanceAU: 1, angleDeg: 90),
            colorScheme: colorScheme,
            pose: PlanetModelPose()
        )
        let image = try #require(await PlanetShareCardView.render(request))
        #expect(image.width == 1500)
        
        let data = try #require(ShareCardImage.pngData(image))
        // Kept with the test results, to look over by eye.
        Attachment.record(data, named: "\(request.fileName).png")
    }
    
    @Test func orreryCardRendersAsAPNG() async throws {
        let planets = PlanetConfig.all.map { PlanetValue(name: $0.name, distanceAU: 1, angleDeg: 45) }
        let request = OrreryShareRequest(
            snapshot: DaySnapshot(date: date, planets: planets, moonPhaseDeg: 90),
            showOrbits: true, showLabels: true, showSunHalo: true, colorScheme: .light
        )
        let image = try #require(await request.render())
        // The 320pt chart inside 24pt of frame on each side.
        #expect(image.width == 1104)
        #expect(request.fileName.hasPrefix("OrreryCalendar-"))
        
        let data = try #require(ShareCardImage.pngData(image))
        Attachment.record(data, named: "\(request.fileName).png")
    }
    
    /// Alpha at a pixel, counted from the top left.
    private func alpha(of image: CGImage, x: Int, y: Int) -> UInt8 {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.draw(image, in: CGRect(x: -x, y: y - image.height + 1, width: image.width, height: image.height))
        return pixel[3]
    }
}
