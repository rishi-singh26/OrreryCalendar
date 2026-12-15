//
//  SkyReport.swift
//  Orrery
//
//  Turns a `DaySnapshot`'s raw heliocentric numbers into what they mean for
//  someone looking up: where each planet sits in Earth's sky, how far away it
//  is in light-travel time, whether it is in retrograde, and a one-line
//  highlight counting down to the next opposition.
//

import Foundation
import AstronomyEngineSwift

/// What one planet is doing in Earth's sky on a given day.
struct PlanetSkyInfo {
    /// Where to look for the planet, from its elongation (the Sun–planet angle
    /// seen from Earth): near the Sun it's lost in glare, east of the Sun it
    /// sets after dusk, west of it rises before dawn, opposite it is up all night.
    enum Visibility {
        case eveningSky
        case morningSky
        case nearSun
        case allNight

        var label: String {
            switch self {
            case .eveningSky: "Evening sky"
            case .morningSky: "Morning sky"
            case .nearSun: "Near the Sun"
            case .allNight: "All night"
            }
        }
    }

    let visibility: Visibility
    let distanceFromEarthAU: Double
    /// Drifting backward against the stars: the planet's geocentric longitude
    /// decreased since the previous cached day.
    let isRetrograde: Bool

    /// Light takes 8.317 minutes to travel 1 AU.
    private var lightMinutes: Double { distanceFromEarthAU * 8.317 }

    /// Light-travel time from the planet, e.g. "13 light-min" or "4.1 light-hr".
    var lightTimeText: String {
        lightMinutes < 60
            ? String(format: "%.0f light-min", lightMinutes)
            : String(format: "%.1f light-hr", lightMinutes / 60)
    }

    /// `lightTimeText` spelled out for VoiceOver.
    var lightTimeAccessibilityText: String {
        lightMinutes < 60
            ? String(format: "%.0f light minutes away", lightMinutes)
            : String(format: "%.1f light hours away", lightMinutes / 60)
    }
}

/// Everything `LargeScreenSidebar`'s planets section shows beyond the raw
/// heliocentric numbers. Built from a single snapshot (plus the previous day's,
/// when cached, for retrograde detection) — the sky geometry is derived in the
/// ecliptic plane from positions the snapshot already holds, so no engine calls
/// are needed per planet. Only the opposition countdown's refinement queries
/// the engine, a handful of longitude evaluations per snapshot.
struct SkyReport {
    /// `CelestialBody`'s lowercase raw value, which is what snapshots key planets by.
    static let earthName = CelestialBody.earth.rawValue

    private let infos: [String: PlanetSkyInfo]
    /// E.g. "Mars reaches opposition in 47 days — growing bigger and brighter."
    let highlight: String?

    /// `nil` for Earth and for bodies missing from the snapshot.
    func info(for planetName: String) -> PlanetSkyInfo? { infos[planetName] }

    init(snapshot: DaySnapshot, previousSnapshot: DaySnapshot?) {
        guard let earth = snapshot.planetValue(named: Self.earthName) else {
            infos = [:]
            highlight = nil
            return
        }

        let earthPos = Self.position(of: earth)
        let previousEarth = previousSnapshot?.planetValue(named: Self.earthName)

        var infos: [String: PlanetSkyInfo] = [:]
        for value in snapshot.planets where value.name != Self.earthName {
            // Sun and planet directions as seen from Earth, in the ecliptic plane.
            let sunDir = -earthPos
            let planetDir = Self.position(of: value) - earthPos

            // Signed elongation: positive = planet east of the Sun (evening sky).
            let cross = sunDir.x * planetDir.y - sunDir.y * planetDir.x
            let dot = (sunDir * planetDir).sum()
            let signedElongationDeg = atan2(cross, dot) * 180 / .pi

            let visibility: PlanetSkyInfo.Visibility = switch abs(signedElongationDeg) {
            case ..<15: .nearSun
            case 150...: .allNight
            default: signedElongationDeg > 0 ? .eveningSky : .morningSky
            }

            var isRetrograde = false
            if let previousEarth,
               let previousValue = previousSnapshot?.planetValue(named: value.name) {
                let yesterdayDir = Self.position(of: previousValue) - Self.position(of: previousEarth)
                let geoLongitude = atan2(planetDir.y, planetDir.x) * 180 / .pi
                let previousGeoLongitude = atan2(yesterdayDir.y, yesterdayDir.x) * 180 / .pi
                isRetrograde = Self.signedWrap(geoLongitude - previousGeoLongitude) < 0
            }

            infos[value.name] = PlanetSkyInfo(
                visibility: visibility,
                distanceFromEarthAU: (planetDir * planetDir).sum().squareRoot(),
                isRetrograde: isRetrograde
            )
        }

        self.infos = infos
        self.highlight = Self.makeHighlight(snapshot: snapshot, earth: earth)
    }

    // MARK: - Opposition highlight

    /// The soonest opposition among the outer planets. An outer planet is at
    /// opposition when its heliocentric longitude matches Earth's; Earth closes
    /// that gap at the pair's relative mean motion, which gives an estimate that
    /// a few Newton steps against the engine's true longitudes then sharpen to
    /// the day (mean motion alone can be weeks off for Mars, whose orbit is
    /// noticeably eccentric).
    private static func makeHighlight(snapshot: DaySnapshot, earth: PlanetValue) -> String? {
        let earthRate = 360 / AstronomyEngine.orbitalPeriodDays(body: .earth)
        
        // Every candidate is refined before comparing: the mean-motion estimates of two
        // planets can sit within weeks of each other, so ranking on them alone can pick
        // the wrong one.
        var best: (name: String, days: Double)?
        for value in snapshot.planets {
            guard
                value.distanceAU > earth.distanceAU,
                let body = CelestialBody(rawValue: value.name)
                    else { continue }
            let rate = earthRate - 360 / AstronomyEngine.orbitalPeriodDays(body: body)
            guard rate > 0 else { continue }
            
            // A gap just under 360° is an opposition that passed (or is landing) within
            // the last day or so: read it as "now", not as a synodic period from now.
            var gap = positiveMod(value.angleDeg - earth.angleDeg)
            if gap > 360 - rate { gap -= 360 }
            var days = gap / rate
            
            for _ in 0..<3 {
                let time = AstronomyEngine.time(for: snapshot.date.addingTimeInterval(days * 86_400))
                guard
                    let planetLongitude = try? AstronomyEngine.eclipticLongitude(body: body, time: time),
                    let earthLongitude = try? AstronomyEngine.eclipticLongitude(body: .earth, time: time)
                        else { break }
                days += signedWrap(planetLongitude - earthLongitude) / rate
            }
            
            if best.map({ days < $0.days }) ?? true {
                best = (value.name, days)
            }
        }
        guard let best else { return nil }
        
        let name = PlanetConfig.all.first { $0.name == best.name }?.displayName ?? best.name
        return highlightText(planet: name, days: max(best.days, 0))
    }
    
    static func highlightText(planet: String, days: Double) -> String {
        switch Int(days.rounded()) {
        case ..<1:
            "\(planet) is at opposition tonight — closest, brightest and up all night."
        case 1:
            "\(planet) reaches opposition tomorrow — nearly at its biggest and brightest."
        case let d where d <= 45:
            "\(planet) reaches opposition in \(d) days — growing bigger and brighter."
        case let d where d <= 100:
            "\(planet) reaches opposition in \(Int((Double(d) / 7).rounded())) weeks."
        case let d:
            "\(planet) reaches opposition in about \(Int((Double(d) / 30.44).rounded())) months."
        }
    }

    // MARK: - Geometry helpers

    /// The body's position in the ecliptic plane, in AU, from its heliocentric
    /// longitude and distance. Ecliptic latitude is ignored — the planets sit
    /// within a few degrees of the plane, far below what these labels resolve.
    private static func position(of value: PlanetValue) -> SIMD2<Double> {
        let radians = value.angleDeg * .pi / 180
        return SIMD2(value.distanceAU * cos(radians), value.distanceAU * sin(radians))
    }

    private static func positiveMod(_ degrees: Double) -> Double {
        let m = degrees.truncatingRemainder(dividingBy: 360)
        return m < 0 ? m + 360 : m
    }

    /// Wraps to (-180, 180].
    private static func signedWrap(_ degrees: Double) -> Double {
        let m = positiveMod(degrees)
        return m > 180 ? m - 360 : m
    }
}
