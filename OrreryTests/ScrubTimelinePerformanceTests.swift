//
//  ScrubTimelinePerformanceTests.swift
//  OrreryTests
//
//  Measures the per-scrubbed-day CPU cost of the scrub timeline's non-rendering work
//  before vs. after the scrub optimizations, and checks the optimized math is
//  identical to the old `Calendar`-based math. The "legacy" functions below are
//  verbatim copies of the pre-optimization code. Results are printed (search the test
//  log for "[ScrubPerf]") so the exact numbers can be read after a run.
//

import Testing
import Foundation
@testable import Orrery

struct ScrubTimelinePerformanceTests {
    
    // MARK: - Legacy (pre-optimization) implementations
    
    private enum Legacy {
        static func dayCount(minDate: Date, maxDate: Date) -> Int {
            max((try? UTCDay.dayCount(from: minDate, to: maxDate)) ?? 0, 0)
        }
        static func index(for date: Date, minDate: Date, dayCount: Int) -> Int {
            let days = (try? UTCDay.dayCount(from: minDate, to: date)) ?? 0
            return max(min(days, dayCount), 0)
        }
        static func date(forIndex index: Int, minDate: Date) -> Date {
            UTCDay.calendar.date(byAdding: .day, value: index, to: minDate) ?? minDate
        }
    }
    
    // MARK: - Helpers
    
    private static let scrubbedDays = 365
    private static let iterations = 5
    
    private static func range(years: Int) -> (min: Date, max: Date) {
        (utcDate(year: 2026 - years, month: 1, day: 1), utcDate(year: 2026 + years, month: 12, day: 31))
    }
    
    /// Best-of-N wall time in milliseconds.
    private static func measureMs(_ body: () -> Void) -> Double {
        var best = Double.infinity
        for _ in 0..<iterations {
            let start = ContinuousClock.now
            body()
            let d = ContinuousClock.now - start
            let ms = Double(d.components.seconds) * 1000 + Double(d.components.attoseconds) / 1e15
            best = min(best, ms)
        }
        return best
    }
    
    /// Prints and attaches the line to the test result (Swift Testing's stdout is not
    /// surfaced by `xcodebuild` for hosted tests; attachments are in the `.xcresult`).
    private static func report(_ line: String) {
        print(line)
        Attachment.record(line, named: "perf-\(UUID().uuidString).txt")
    }
    
    // MARK: - Equivalence
    
    @Test func optimizedDayMath_matchesLegacyCalendarMath() {
        let (minDate, maxDate) = Self.range(years: 50)
        #expect(ScrubTimelineMath.dayCount(minDate: minDate, maxDate: maxDate)
                == Legacy.dayCount(minDate: minDate, maxDate: maxDate))
        let count = Legacy.dayCount(minDate: minDate, maxDate: maxDate)
        for i in stride(from: 0, through: count, by: 7) {
            let legacyDate = Legacy.date(forIndex: i, minDate: minDate)
            #expect(ScrubTimelineMath.date(forIndex: i, minDate: minDate) == legacyDate)
            #expect(ScrubTimelineMath.index(for: legacyDate, minDate: minDate, dayCount: count)
                    == Legacy.index(for: legacyDate, minDate: minDate, dayCount: count))
        }
        // Out-of-range dates clamp identically.
        for date in [minDate.addingTimeInterval(-86_400 * 30), maxDate.addingTimeInterval(86_400 * 30)] {
            #expect(ScrubTimelineMath.index(for: date, minDate: minDate, dayCount: count)
                    == Legacy.index(for: date, minDate: minDate, dayCount: count))
        }
    }
    
    // MARK: - Performance
    
    /// Per scrubbed day, old code ran in `ScrubTimelineView.init` (parent re-render):
    /// dayCount + index + a full boundary-set rebuild; then in the selection path:
    /// index(for:) x2 + date(forIndex:). New code: arithmetic day math and a cache hit.
    @Test(arguments: [10, 20, 50, 100], BoundaryTickFrequency.allCases)
    func perScrubbedDayCost_legacyVsOptimized(years: Int, frequency: BoundaryTickFrequency) {
        let (minDate, maxDate) = Self.range(years: years)
        let count = Legacy.dayCount(minDate: minDate, maxDate: maxDate)
        let selected = utcDate(year: 2026, month: 6, day: 1)
        var sink = 0
        
        let legacyMs = Self.measureMs {
            for day in 0..<Self.scrubbedDays {
                let d = Legacy.dayCount(minDate: minDate, maxDate: maxDate)
                sink &+= Legacy.index(for: selected, minDate: minDate, dayCount: d)
                sink &+= ScrubTimelineMath.boundaryIndices(minDate: minDate, maxDate: maxDate, frequency: frequency).count
                sink &+= Legacy.index(for: selected, minDate: minDate, dayCount: d)
                let newDate = Legacy.date(forIndex: day % count, minDate: minDate)
                sink &+= Legacy.index(for: newDate, minDate: minDate, dayCount: d)
            }
        }
        
        let cache = BoundaryIndexCache()
        let newMs = Self.measureMs {
            for day in 0..<Self.scrubbedDays {
                let d = ScrubTimelineMath.dayCount(minDate: minDate, maxDate: maxDate)
                sink &+= ScrubTimelineMath.index(for: selected, minDate: minDate, dayCount: d)
                sink &+= cache.indices(minDate: minDate, maxDate: maxDate, frequency: frequency).count
                sink &+= ScrubTimelineMath.index(for: selected, minDate: minDate, dayCount: d)
                let newDate = ScrubTimelineMath.date(forIndex: day % count, minDate: minDate)
                sink &+= ScrubTimelineMath.index(for: newDate, minDate: minDate, dayCount: d)
            }
        }
        
        let perDayLegacyUs = legacyMs / Double(Self.scrubbedDays) * 1000
        let perDayNewUs = newMs / Double(Self.scrubbedDays) * 1000
        Self.report(String(format: "[ScrubPerf] ±%3dy %-14@ legacy %8.3f ms (%9.2f µs/day)  new %7.3f ms (%7.2f µs/day)  speedup %.0fx  (sink %d)",
                     years, frequency.rawValue as NSString, legacyMs, perDayLegacyUs, newMs, perDayNewUs,
                     legacyMs / max(newMs, 0.0001), sink))
        
        Self.report(String(format: "[ScrubPerf]        frame budget @120Hz = 8.33 ms; legacy per-day %.3f ms, new %.4f ms",
                     perDayLegacyUs / 1000, perDayNewUs / 1000))
        #expect(newMs < legacyMs)
    }
    
    /// Cache correctness: hit returns the same set, miss on any key change recomputes.
    @Test func boundaryCache_hitsAndInvalidates() {
        let (minDate, maxDate) = Self.range(years: 5)
        let cache = BoundaryIndexCache()
        let a = cache.indices(minDate: minDate, maxDate: maxDate, frequency: .monthly)
        #expect(a == ScrubTimelineMath.boundaryIndices(minDate: minDate, maxDate: maxDate, frequency: .monthly))
        #expect(cache.indices(minDate: minDate, maxDate: maxDate, frequency: .monthly) == a)
        let b = cache.indices(minDate: minDate, maxDate: maxDate, frequency: .weekly)
        #expect(b != a)
        let shifted = minDate.addingTimeInterval(86_400 * 3)
        #expect(cache.indices(minDate: shifted, maxDate: maxDate, frequency: .weekly)
                == ScrubTimelineMath.boundaryIndices(minDate: shifted, maxDate: maxDate, frequency: .weekly))
    }
}
