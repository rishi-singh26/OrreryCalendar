//
//  PlanetMeasurementsProvider.swift
//  Orrery
//

import Foundation
import AstronomyEngineSwift

/// One labeled row in `PlanetDetailView`'s measurements list.
struct PlanetMeasurement: Identifiable {
    let id: String
    let label: String
    let value: String
}

/// Computes live, per-date measurements for a single planet — distances to every
/// other body, orbital period, and apparent magnitude. Unlike `PlanetEngineClient`
/// (which precomputes/caches every planet for every day in a wide range), this only
/// ever computes for one planet on one date at a time, so it stays synchronous and
/// uncached.
enum PlanetMeasurementsProvider {
    private static let kmPerAU = 149_597_870.7
    
    /// All rows for `planet` on `date`: distance from the Sun and every other planet
    /// (Sun first, then Mercury→Neptune, skipping `planet` itself), then orbital
    /// period, then apparent magnitude. Rows the engine can't compute for this body
    /// (e.g. magnitude when `planet` is Earth) are simply omitted.
    static func measurements(for planet: PlanetConfig, on date: Date) -> [PlanetMeasurement] {
        guard let selectedBody = CelestialBody(rawValue: planet.name) else { return [] }
        let time = AstronomyEngine.time(for: date)
        
        var rows: [PlanetMeasurement] = []
        
        rows.append(PlanetMeasurement(
            id: "orbital-period",
            label: "Orbital Period",
            value: formatOrbitalPeriod(days: AstronomyEngine.orbitalPeriodDays(body: selectedBody))
        ))
        
        let referenceBodies: [CelestialBody] = [.sun] + orderedPlanets
        for body in referenceBodies where body != selectedBody {
            guard let au = try? AstronomyEngine.distance(from: body, to: selectedBody, time: time) else { continue }
            rows.append(PlanetMeasurement(
                id: "distance-\(body.rawValue)",
                label: "Distance from \(displayName(for: body))",
                value: formatDistance(au: au)
            ))
        }
        
        if let illumination = try? AstronomyEngine.illumination(body: selectedBody, time: time) {
            rows.append(PlanetMeasurement(
                id: "apparent-magnitude",
                label: "Apparent Magnitude",
                value: String(format: "%.2f", illumination.magnitude)
            ))
        }
        
        return rows
    }
    
    /// `measurements(for:on:)` with the ecliptic longitude, sunlight travel time and mean
    /// radius added after the distance from the Sun, as the large screen's Planets page and
    /// the planet share card list them. `value` is the planet in that date's cached
    /// snapshot; without it, the two rows that depend on it are left out.
    static func detailedMeasurements(for planet: PlanetConfig, on date: Date, value: PlanetValue?) -> [PlanetMeasurement] {
        var rows = measurements(for: planet, on: date)
        var extra: [PlanetMeasurement] = []
        if let value {
            extra.append(PlanetMeasurement(id: "longitude", label: "Ecliptic Longitude", value: String(format: "%.1f°", value.angleDeg)))
            // Light takes 8.317 minutes to travel 1 AU.
            extra.append(PlanetMeasurement(id: "light-time", label: "Sunlight Travel Time", value: String(format: "%.1f min", value.distanceAU * 8.317)))
        }
        extra.append(PlanetMeasurement(id: "radius", label: "Mean Radius", value: "\(planet.meanRadiusKm.formatted()) km"))
        
        let insertionIndex = rows.firstIndex { $0.id == "distance-sun" }.map { $0 + 1 } ?? rows.endIndex
        rows.insert(contentsOf: extra, at: insertionIndex)
        return rows
    }
    
    private static func displayName(for body: CelestialBody) -> String {
        body == .sun ? "Sun" : (PlanetConfig.config(named: body.rawValue)?.displayName ?? body.rawValue.capitalized)
    }
    
    private static func formatDistance(au: Double) -> String {
        let km = au * kmPerAU
        switch km {
        case ..<1_000_000: return String(format: "%.0f thousand km", km / 1_000)
        case ..<1_000_000_000: return String(format: "%.2f million km", km / 1_000_000)
        default: return String(format: "%.2f billion km", km / 1_000_000_000)
        }
    }
    
    private static func formatOrbitalPeriod(days: Double) -> String {
        String(format: "%.1f days (%.2f years)", days, days / 365.25)
    }
}

extension PlanetConfig {
    var tagline: String {
        switch name {
        case "mercury": "Closest to the Sun"
        case "venus": "Wrapped in cloud"
        case "earth": "Home"
        case "mars": "The red planet"
        case "jupiter": "The largest planet"
        case "saturn": "The ringed giant"
        case "uranus": "The tilted ice giant"
        default: "The farthest planet"
        }
    }
    
    var meanRadiusKm: Int {
        switch name {
        case "mercury": 2_440
        case "venus": 6_052
        case "earth": 6_371
        case "mars": 3_390
        case "jupiter": 69_911
        case "saturn": 58_232
        case "uranus": 25_362
        default: 24_622
        }
    }
}
