//
//  SkyReportTests.swift
//  OrreryTests
//

import Testing
import Foundation
@testable import AstronomyEngineSwift
@testable import Orrery

/// Coverage for `SkyReport` (Orrery/Core/Astronomy/SkyReport.swift): the sidebar's
/// plain-language view of a snapshot. Geometry is pinned with hand-built snapshots whose
/// answers follow from the coordinates alone; the engine-backed tests then check that the
/// real sky agrees (distances, visibility, retrograde, the opposition countdown).
struct SkyReportTests {
    
    // MARK: - Fixtures
    
    private static let earth = SkyReport.earthName
    
    /// Earth at heliocentric longitude 0° and 1 AU — position (1, 0) — so the Sun lies in
    /// direction (-1, 0) as seen from Earth, and the other planets' placement is plain
    /// trigonometry.
    private static let earthValue = PlanetValue(name: earth, distanceAU: 1, angleDeg: 0)
    
    private static func snapshot(_ planets: [PlanetValue], earth: PlanetValue = earthValue) -> DaySnapshot {
        DaySnapshot(date: utcDate(year: 2026, month: 12, day: 15), planets: [earth] + planets, moonPhaseDeg: 0)
    }
    
    /// A planet placed `distance` AU from Earth, `elongationDeg` away from the Sun in the
    /// sky; positive is east of the Sun (a larger geocentric longitude, the evening sky).
    private static func planet(_ name: String = "mars", elongationDeg: Double, distance: Double = 1) -> PlanetValue {
        let phi = elongationDeg * .pi / 180
        let x = 1 - distance * cos(phi)
        let y = -distance * sin(phi)
        var angle = atan2(y, x) * 180 / .pi
        if angle < 0 { angle += 360 }
        return PlanetValue(name: name, distanceAU: hypot(x, y), angleDeg: angle)
    }
    
    private static func report(_ planets: [PlanetValue], previous: [PlanetValue]? = nil) -> SkyReport {
        SkyReport(
            snapshot: snapshot(planets),
            previousSnapshot: previous.map { snapshot($0) }
        )
    }
    
    // MARK: - Visibility
    
    @Test func earthIsKeyedByTheLowercaseBodyName() {
        // Snapshots key planets by `CelestialBody.rawValue`; a capitalised name matches
        // nothing and silently blanks the whole section.
        #expect(SkyReport.earthName == "earth")
        #expect(PlanetEngineClient.bodyNames.contains(SkyReport.earthName))
    }
    
    @Test func planetEastOfTheSunIsInTheEveningSky() throws {
        let info = try #require(Self.report([Self.planet(elongationDeg: 60)]).info(for: "mars"))
        #expect(info.visibility == .eveningSky)
    }
    
    @Test func planetWestOfTheSunIsInTheMorningSky() throws {
        let info = try #require(Self.report([Self.planet(elongationDeg: -60)]).info(for: "mars"))
        #expect(info.visibility == .morningSky)
    }
    
    @Test func planetBehindTheSunIsNearTheSun() throws {
        let info = try #require(Self.report([Self.planet(elongationDeg: 0)]).info(for: "mars"))
        #expect(info.visibility == .nearSun)
    }
    
    @Test func planetOppositeTheSunIsUpAllNight() throws {
        let info = try #require(Self.report([Self.planet(elongationDeg: 180)]).info(for: "mars"))
        #expect(info.visibility == .allNight)
    }
    
    @Test(arguments: [
        (14.9, PlanetSkyInfo.Visibility.nearSun),
        (15.1, .eveningSky),
        (149.9, .eveningSky),
        (150.1, .allNight),
        (-14.9, .nearSun),
        (-15.1, .morningSky),
        (-149.9, .morningSky),
        (-150.1, .allNight),
    ])
    func visibilityThresholds(elongationDeg: Double, expected: PlanetSkyInfo.Visibility) throws {
        let info = try #require(Self.report([Self.planet(elongationDeg: elongationDeg)]).info(for: "mars"))
        #expect(info.visibility == expected)
    }
    
    // MARK: - Distance and light time
    
    @Test func distanceFromEarthIsMeasuredFromEarthNotTheSun() throws {
        let info = try #require(Self.report([Self.planet(elongationDeg: 90, distance: 3)]).info(for: "mars"))
        #expect(abs(info.distanceFromEarthAU - 3) < 1e-9)
    }
    
    @Test func lightTimeUnderAnHourIsInMinutes() throws {
        // 1 AU is 8.317 light-minutes; 5 AU is 41.6.
        let near = try #require(Self.report([Self.planet(elongationDeg: 90, distance: 1)]).info(for: "mars"))
        #expect(near.lightTimeText == "8 light-min")
        #expect(near.lightTimeAccessibilityText == "8 light minutes away")
        
        let far = try #require(Self.report([Self.planet(elongationDeg: 90, distance: 5)]).info(for: "mars"))
        #expect(far.lightTimeText == "42 light-min")
    }
    
    @Test func lightTimeOfAnHourOrMoreIsInHours() throws {
        // 8 AU is 66.5 light-minutes.
        let info = try #require(Self.report([Self.planet(elongationDeg: 90, distance: 8)]).info(for: "mars"))
        #expect(info.lightTimeText == "1.1 light-hr")
        #expect(info.lightTimeAccessibilityText == "1.1 light hours away")
    }
    
    // MARK: - Retrograde
    
    /// An outer planet fixed at longitude 0°, 5 AU out, with Earth passing it: Earth is at
    /// `earthAngle` degrees, so seen from Earth the planet's longitude falls as Earth
    /// overtakes it (retrograde) and rises as Earth pulls away the other way.
    private static func overtakingSnapshot(earthAngle: Double) -> DaySnapshot {
        DaySnapshot(
            date: utcDate(year: 2026, month: 12, day: 15),
            planets: [
                PlanetValue(name: earth, distanceAU: 1, angleDeg: earthAngle),
                PlanetValue(name: "jupiter", distanceAU: 5, angleDeg: 0),
            ],
            moonPhaseDeg: 0
        )
    }
    
    @Test func planetEarthIsOvertakingIsRetrograde() throws {
        let report = SkyReport(
            snapshot: Self.overtakingSnapshot(earthAngle: 0),
            previousSnapshot: Self.overtakingSnapshot(earthAngle: 359)
        )
        #expect(try #require(report.info(for: "jupiter")).isRetrograde)
    }
    
    @Test func planetMovingForwardIsNotRetrograde() throws {
        // The same two days played in reverse: the geocentric longitude rises.
        let report = SkyReport(
            snapshot: Self.overtakingSnapshot(earthAngle: 359),
            previousSnapshot: Self.overtakingSnapshot(earthAngle: 0)
        )
        #expect(try !#require(report.info(for: "jupiter")).isRetrograde)
    }
    
    @Test func noPreviousDayMeansNotRetrograde() throws {
        let report = SkyReport(snapshot: Self.overtakingSnapshot(earthAngle: 0), previousSnapshot: nil)
        #expect(try !#require(report.info(for: "jupiter")).isRetrograde)
    }
    
    @Test func previousDayMissingThePlanetMeansNotRetrograde() throws {
        let report = Self.report([Self.planet(elongationDeg: 60)], previous: [])
        #expect(try !#require(report.info(for: "mars")).isRetrograde)
    }
    
    @Test func retrogradeComparisonSurvivesTheLongitudeWrapAround() throws {
        // The planet's geocentric longitude crosses 0°/360° between the two days, which a
        // plain subtraction would read as a jump of nearly a full turn.
        func snapshot(earthAngle: Double, planetAngle: Double) -> DaySnapshot {
            DaySnapshot(
                date: utcDate(year: 2026, month: 12, day: 15),
                planets: [
                    PlanetValue(name: SkyReport.earthName, distanceAU: 1, angleDeg: earthAngle),
                    PlanetValue(name: "jupiter", distanceAU: 5, angleDeg: planetAngle),
                ],
                moonPhaseDeg: 0
            )
        }
        let report = SkyReport(
            snapshot: snapshot(earthAngle: 180, planetAngle: 180.0),
            previousSnapshot: snapshot(earthAngle: 179, planetAngle: 180.0)
        )
        // Straight across the Sun, planet at 180° with Earth passing: still just retrograde.
        #expect(try #require(report.info(for: "jupiter")).isRetrograde)
    }
    
    // MARK: - Degenerate input
    
    @Test func earthHasNoSkyInfo() {
        let report = Self.report([Self.planet(elongationDeg: 60)])
        #expect(report.info(for: SkyReport.earthName) == nil)
    }
    
    @Test func snapshotWithoutEarthProducesAnEmptyReport() {
        let report = SkyReport(
            snapshot: DaySnapshot(
                date: utcDate(year: 2026, month: 12, day: 15),
                planets: [PlanetValue(name: "mars", distanceAU: 1.5, angleDeg: 10)],
                moonPhaseDeg: 0
            ),
            previousSnapshot: nil
        )
        #expect(report.info(for: "mars") == nil)
        #expect(report.highlight == nil)
    }
    
    @Test func unknownPlanetNamesAreIgnoredByTheHighlight() {
        let report = Self.report([PlanetValue(name: "pluto", distanceAU: 40, angleDeg: 90)])
        #expect(report.highlight == nil)
    }
    
    // MARK: - Highlight wording
    
    @Test(arguments: [
        (0.0, "Mars is at opposition tonight — closest, brightest and up all night."),
        (0.4, "Mars is at opposition tonight — closest, brightest and up all night."),
        (1.0, "Mars reaches opposition tomorrow — nearly at its biggest and brightest."),
        (2.0, "Mars reaches opposition in 2 days — growing bigger and brighter."),
        (45.0, "Mars reaches opposition in 45 days — growing bigger and brighter."),
        (46.0, "Mars reaches opposition in 7 weeks."),   // 6.6 weeks rounds up, not down to 6
        (100.0, "Mars reaches opposition in 14 weeks."),
        (101.0, "Mars reaches opposition in about 3 months."),
        (400.0, "Mars reaches opposition in about 13 months."),
    ])
    func highlightWording(days: Double, expected: String) {
        #expect(SkyReport.highlightText(planet: "Mars", days: days) == expected)
    }
    
    // MARK: - Engine-backed
    
    /// A snapshot straight from the engine for `date`, the way the app's cache holds one.
    private static func engineSnapshot(_ date: Date) throws -> DaySnapshot {
        let time = AstronomyEngine.time(for: date)
        let planets = try PlanetConfig.all.map { config in
            let body = try #require(CelestialBody(rawValue: config.name))
            return PlanetValue(
                name: config.name,
                distanceAU: try AstronomyEngine.helioDistance(body: body, time: time),
                angleDeg: try AstronomyEngine.eclipticLongitude(body: body, time: time)
            )
        }
        return DaySnapshot(date: date, planets: planets, moonPhaseDeg: try AstronomyEngine.moonPhase(time: time))
    }
    
    private static func engineReport(_ date: Date) throws -> SkyReport {
        SkyReport(
            snapshot: try engineSnapshot(date),
            previousSnapshot: try engineSnapshot(UTCDay.previousDay(before: date))
        )
    }
    
    @Test(arguments: [
        utcDate(year: 2026, month: 12, day: 15),
        utcDate(year: 2027, month: 6, day: 1),
        utcDate(year: 2024, month: 3, day: 20),
        utcDate(year: 2030, month: 9, day: 9),
    ])
    func distanceFromEarthMatchesTheEngine(date: Date) throws {
        let report = try Self.engineReport(date)
        for config in PlanetConfig.all where config.name != SkyReport.earthName {
            let info = try #require(report.info(for: config.name))
            let body = try #require(CelestialBody(rawValue: config.name))
            let exact = try AstronomyEngine.distance(from: body, to: .earth, date: date)
            // The report works in the ecliptic plane, ignoring planets' few degrees of
            // latitude, which barely moves a distance.
            #expect(abs(info.distanceFromEarthAU - exact) / exact < 0.03, "\(config.name) on \(date)")
        }
    }
    
    @Test func skyOnDecember15Of2026() throws {
        // What the app showed for this date in the simulator.
        let report = try Self.engineReport(utcDate(year: 2026, month: 12, day: 15))
        func info(_ name: String) throws -> PlanetSkyInfo { try #require(report.info(for: name)) }
        
        #expect(try info("mercury").visibility == .nearSun)
        #expect(try info("venus").visibility == .morningSky)
        #expect(try info("mars").visibility == .morningSky)
        #expect(try info("jupiter").visibility == .morningSky)
        #expect(try info("saturn").visibility == .eveningSky)
        #expect(try info("uranus").visibility == .allNight)
        #expect(try info("neptune").visibility == .eveningSky)
        
        #expect(try info("jupiter").isRetrograde)
        #expect(try info("uranus").isRetrograde)
        #expect(try !info("mars").isRetrograde)
        #expect(try !info("venus").isRetrograde)
        
        #expect(try info("venus").lightTimeText == "4 light-min")
        #expect(try info("saturn").lightTimeText == "1.3 light-hr")
    }
    
    @Test func nearestOppositionIsJupiterInDecember2026() throws {
        // Jupiter's next opposition is in February 2027, ahead of Mars's later that month.
        let highlight = try #require(try Self.engineReport(utcDate(year: 2026, month: 12, day: 15)).highlight)
        #expect(highlight.hasPrefix("Jupiter reaches opposition in"), "\(highlight)")
        #expect(highlight.hasSuffix("weeks."), "\(highlight)")
    }
    
    @Test func countdownToJupiterOpposition2026IsAccurateAndTicksDown() throws {
        // Jupiter's opposition fell on 2026-01-10. Five days before, the countdown reads
        // about five days (allowing a day for ecliptic-versus-equatorial opposition).
        let fiveDaysOut = try #require(try Self.engineReport(utcDate(year: 2026, month: 1, day: 5)).highlight)
        let days = try #require(Self.days(in: fiveDaysOut), "\(fiveDaysOut)")
        #expect(fiveDaysOut.hasPrefix("Jupiter reaches opposition in"), "\(fiveDaysOut)")
        #expect((4...6).contains(days), "\(fiveDaysOut)")
        
        // And one day later it has dropped by one.
        let fourDaysOut = try #require(try Self.engineReport(utcDate(year: 2026, month: 1, day: 6)).highlight)
        #expect(try #require(Self.days(in: fourDaysOut)) == days - 1, "\(fourDaysOut)")
    }
    
    @Test func oppositionDayReadsTonightRatherThanAYearAhead() throws {
        // Right at opposition the longitude gap is a hair either side of 0°/360°; both must
        // read as "now", never as a whole synodic period away.
        for day in 9...11 {
            let highlight = try #require(try Self.engineReport(utcDate(year: 2026, month: 1, day: day)).highlight)
            #expect(highlight.hasPrefix("Jupiter"), "Jan \(day): \(highlight)")
            #expect(!highlight.contains("months") && !highlight.contains("weeks"), "Jan \(day): \(highlight)")
        }
    }
    
    @Test func countdownPicksTheSoonerOfTwoCloseOppositions() throws {
        // Jan 2027: Jupiter (Feb 10) is due before Mars (Feb 19), nine days apart, so it must
        // win even though the two raw estimates are close.
        let highlight = try #require(try Self.engineReport(utcDate(year: 2027, month: 1, day: 20)).highlight)
        #expect(highlight.hasPrefix("Jupiter"), "\(highlight)")
        
        // Once Jupiter's has passed, Mars's is next.
        let after = try #require(try Self.engineReport(utcDate(year: 2027, month: 2, day: 13)).highlight)
        #expect(after.hasPrefix("Mars"), "\(after)")
    }
    
    /// The number in "... opposition in N days", when it's given in days.
    private static func days(in highlight: String) -> Int? {
        highlight.firstMatch(of: /in (\d+) days/).flatMap { Int($0.1) }
    }
}
