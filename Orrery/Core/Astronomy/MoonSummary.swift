//
//  MoonSummary.swift
//  Orrery
//

import Foundation
import AstronomyEngineSwift

/// The Moon readouts the large screen shows for one day, derived from its phase angle.
struct MoonSummary {
    private static let synodicMonthDays = 29.530589
    private static let kmPerAU = 149_597_870.7
    
    private let snapshot: DaySnapshot
    
    init(snapshot: DaySnapshot) {
        self.snapshot = snapshot
    }
    
    /// Position in the cycle, `0..<1`: 0 = new, 0.5 = full.
    var fraction: Double { snapshot.moonPhaseDeg / 360 }
    
    var illuminatedPercent: Int {
        Int((snapshot.illuminatedFraction * 100).rounded())
    }
    
    /// Each of the eight names covers 45°, centered on its own angle.
    var phaseName: String {
        let names = [
            "New Moon", "Waxing Crescent", "First Quarter", "Waxing Gibbous",
            "Full Moon", "Waning Gibbous", "Last Quarter", "Waning Crescent"
        ]
        return names[Int((snapshot.moonPhaseDeg + 22.5) / 45) % names.count]
    }
    
    /// `phaseName` without the trailing "Moon".
    var shortPhaseName: String {
        phaseName.replacingOccurrences(of: " Moon", with: "")
    }
    
    /// Days since the last new moon, assuming an average-length month.
    private var ageDays: Double { fraction * Self.synodicMonthDays }
    
    var ageText: String {
        String(format: "%.1f days", ageDays)
    }
    
    var distanceText: String? {
        guard let au = try? AstronomyEngine.distance(from: .earth, to: .moon, date: snapshot.date) else { return nil }
        return "\(Int((au * Self.kmPerAU).rounded()).formatted()) km"
    }
    
    /// Whichever of the full or new moon comes first.
    var nextPhaseText: String {
        let daysToNew = Self.synodicMonthDays - ageDays
        var daysToFull = Self.synodicMonthDays / 2 - ageDays
        if daysToFull < 0 { daysToFull += Self.synodicMonthDays }
        
        let isFullNext = daysToFull < daysToNew
        let days = max(1, Int((isFullNext ? daysToFull : daysToNew).rounded()))
        return "\(isFullNext ? "Full" : "New") Moon in \(days) \(days == 1 ? "day" : "days")"
    }
}
