//
//  ScrubTimelineDayMathTests.swift
//  OrreryTests
//
//  Correctness tests for the arithmetic day math in `ScrubTimelineMath`
//  (`dayCount`, `index`, `date`), `BoundaryIndexCache`, `monthStartIndices`,
//  and `ScrollPhase.isUserDriven`.
//

import Testing
import Foundation
import SwiftUI
@testable import Orrery

struct ScrubTimelineDayMathTests {
    
    private let day: TimeInterval = 86_400
    
    // MARK: - dayCount
    
    @Test func dayCount_sameDayIsZero() {
        let d = utcDate(year: 2026, month: 5, day: 5)
        #expect(ScrubTimelineMath.dayCount(minDate: d, maxDate: d) == 0)
    }
    
    @Test func dayCount_adjacentDaysIsOne() {
        #expect(ScrubTimelineMath.dayCount(minDate: utcDate(year: 2026, month: 5, day: 5),
                                           maxDate: utcDate(year: 2026, month: 5, day: 6)) == 1)
    }
    
    @Test func dayCount_leapYearHas366DaysBetweenJan1s() {
        #expect(ScrubTimelineMath.dayCount(minDate: utcDate(year: 2024, month: 1, day: 1),
                                           maxDate: utcDate(year: 2025, month: 1, day: 1)) == 366)
        #expect(ScrubTimelineMath.dayCount(minDate: utcDate(year: 2025, month: 1, day: 1),
                                           maxDate: utcDate(year: 2026, month: 1, day: 1)) == 365)
    }
    
    @Test func dayCount_spansLeapDay() {
        #expect(ScrubTimelineMath.dayCount(minDate: utcDate(year: 2024, month: 2, day: 28),
                                           maxDate: utcDate(year: 2024, month: 3, day: 1)) == 2)
    }
    
    @Test func dayCount_reversedRangeClampsToZero() {
        #expect(ScrubTimelineMath.dayCount(minDate: utcDate(year: 2026, month: 5, day: 6),
                                           maxDate: utcDate(year: 2026, month: 5, day: 1)) == 0)
    }
    
    @Test func dayCount_ignoresTimeOfDay() {
        let min = utcDate(year: 2026, month: 5, day: 1).addingTimeInterval(23 * 3600)
        let max = utcDate(year: 2026, month: 5, day: 3).addingTimeInterval(60)
        // Calendar days 1 -> 3, regardless of the clock times.
        #expect(ScrubTimelineMath.dayCount(minDate: min, maxDate: max) == 2)
    }
    
    @Test func dayCount_handlesDatesBefore1970() {
        #expect(ScrubTimelineMath.dayCount(minDate: utcDate(year: 1960, month: 1, day: 1),
                                           maxDate: utcDate(year: 1960, month: 12, day: 31)) == 365) // 1960 is a leap year
        #expect(ScrubTimelineMath.dayCount(minDate: utcDate(year: 1969, month: 12, day: 31),
                                           maxDate: utcDate(year: 1970, month: 1, day: 1)) == 1)
    }
    
    @Test func dayCount_largeRange_matchesUTCDay() throws {
        let min = utcDate(year: 1926, month: 1, day: 1)
        let max = utcDate(year: 2126, month: 12, day: 31)
        #expect(ScrubTimelineMath.dayCount(minDate: min, maxDate: max) == (try UTCDay.dayCount(from: min, to: max)))
    }
    
    // MARK: - index(for:)
    
    @Test func index_atMinIsZeroAndAtMaxIsDayCount() {
        let min = utcDate(year: 2026, month: 1, day: 1)
        let max = utcDate(year: 2026, month: 12, day: 31)
        let count = ScrubTimelineMath.dayCount(minDate: min, maxDate: max)
        #expect(ScrubTimelineMath.index(for: min, minDate: min, dayCount: count) == 0)
        #expect(ScrubTimelineMath.index(for: max, minDate: min, dayCount: count) == count)
    }
    
    @Test func index_clampsOutOfRangeDates() {
        let min = utcDate(year: 2026, month: 1, day: 1)
        let count = 100
        #expect(ScrubTimelineMath.index(for: min.addingTimeInterval(-5 * day), minDate: min, dayCount: count) == 0)
        #expect(ScrubTimelineMath.index(for: min.addingTimeInterval(500 * day), minDate: min, dayCount: count) == count)
    }
    
    @Test func index_midDayMapsToItsCalendarDay() {
        let min = utcDate(year: 2026, month: 1, day: 1)
        let noonDay10 = min.addingTimeInterval(10 * day + 12 * 3600)
        let lastSecondDay10 = min.addingTimeInterval(10 * day + day - 1)
        #expect(ScrubTimelineMath.index(for: noonDay10, minDate: min, dayCount: 400) == 10)
        #expect(ScrubTimelineMath.index(for: lastSecondDay10, minDate: min, dayCount: 400) == 10)
    }
    
    @Test func index_justBeforeMidnightBelongsToPreviousDay() {
        let min = utcDate(year: 2026, month: 1, day: 1)
        #expect(ScrubTimelineMath.index(for: min.addingTimeInterval(-1), minDate: min, dayCount: 10) == 0) // clamped
        #expect(ScrubTimelineMath.index(for: min.addingTimeInterval(day - 1), minDate: min, dayCount: 10) == 0)
        #expect(ScrubTimelineMath.index(for: min.addingTimeInterval(day), minDate: min, dayCount: 10) == 1)
    }
    
    @Test func index_zeroDayCountAlwaysZero() {
        let d = utcDate(year: 2026, month: 1, day: 1)
        #expect(ScrubTimelineMath.index(for: d.addingTimeInterval(9 * day), minDate: d, dayCount: 0) == 0)
    }
    
    // MARK: - date(forIndex:)
    
    @Test func date_indexZeroIsMinDateMidnight() {
        let min = utcDate(year: 2026, month: 3, day: 9)
        #expect(ScrubTimelineMath.date(forIndex: 0, minDate: min) == min)
    }
    
    @Test func date_matchesCalendarAcrossMonthsAndLeapDay() {
        let min = utcDate(year: 2024, month: 1, day: 1)
        for i in [1, 31, 59, 60, 365, 366, 1000, 20_000] {
            let expected = UTCDay.calendar.date(byAdding: .day, value: i, to: min)!
            #expect(ScrubTimelineMath.date(forIndex: i, minDate: min) == expected)
        }
    }
    
    @Test func date_normalizesTimeOfDayToUTCMidnight() {
        let min = utcDate(year: 2026, month: 1, day: 1).addingTimeInterval(15 * 3600)
        #expect(ScrubTimelineMath.date(forIndex: 2, minDate: min) == utcDate(year: 2026, month: 1, day: 3))
    }
    
    @Test func date_handlesPre1970MinDate() {
        let min = utcDate(year: 1900, month: 1, day: 1)
        #expect(ScrubTimelineMath.date(forIndex: 59, minDate: min) == utcDate(year: 1900, month: 3, day: 1)) // 1900 not leap
    }
    
    @Test func dateAndIndex_roundTrip() {
        let min = utcDate(year: 1976, month: 1, day: 1)
        let max = utcDate(year: 2076, month: 12, day: 31)
        let count = ScrubTimelineMath.dayCount(minDate: min, maxDate: max)
        for i in stride(from: 0, through: count, by: 97) {
            let d = ScrubTimelineMath.date(forIndex: i, minDate: min)
            #expect(ScrubTimelineMath.index(for: d, minDate: min, dayCount: count) == i)
        }
        let last = ScrubTimelineMath.date(forIndex: count, minDate: min)
        #expect(last == max)
    }
    
    // MARK: - monthStartIndices
    
    @Test func monthStartIndices_emptyWhenReversed() {
        #expect(ScrubTimelineMath.monthStartIndices(minDate: utcDate(year: 2026, month: 5, day: 2),
                                                    maxDate: utcDate(year: 2026, month: 5, day: 1)).isEmpty)
    }
    
    @Test func monthStartIndices_includesMinWhenOnFirstAndSkipsPartialFirstMonth() {
        let onFirst = utcDate(year: 2026, month: 1, day: 1)
        let end = utcDate(year: 2026, month: 3, day: 31)
        #expect(ScrubTimelineMath.monthStartIndices(minDate: onFirst, maxDate: end) == [0, 31, 59])
        
        let midMonth = utcDate(year: 2026, month: 1, day: 15)
        #expect(ScrubTimelineMath.monthStartIndices(minDate: midMonth, maxDate: end) == [17, 45]) // Feb 1, Mar 1
    }
    
    @Test func monthStartIndices_leapFebruary() {
        let min = utcDate(year: 2024, month: 2, day: 1)
        let max = utcDate(year: 2024, month: 4, day: 1)
        #expect(ScrubTimelineMath.monthStartIndices(minDate: min, maxDate: max) == [0, 29, 60])
    }
    
    // MARK: - Boundary indices: degenerate inputs
    
    @Test func boundaryIndices_emptyForReversedRangeInEveryFrequency() {
        let later = utcDate(year: 2026, month: 6, day: 1)
        let earlier = utcDate(year: 2026, month: 5, day: 1)
        for f in BoundaryTickFrequency.allCases {
            #expect(ScrubTimelineMath.boundaryIndices(minDate: later, maxDate: earlier, frequency: f).isEmpty)
        }
    }
    
    @Test func fixedCadence_nonPositiveIntervalIsEmpty() {
        let a = utcDate(year: 2026, month: 1, day: 1)
        let b = utcDate(year: 2026, month: 2, day: 1)
        #expect(ScrubTimelineMath.fixedCadenceIndices(minDate: a, maxDate: b, intervalDays: 0).isEmpty)
        #expect(ScrubTimelineMath.fixedCadenceIndices(minDate: a, maxDate: b, intervalDays: -3).isEmpty)
    }
    
    @Test func boundaryIndices_singleDayRange() {
        let d = utcDate(year: 2026, month: 1, day: 1) // a Thursday, and a month start
        #expect(ScrubTimelineMath.boundaryIndices(minDate: d, maxDate: d, frequency: .monthly) == [0])
        #expect(ScrubTimelineMath.boundaryIndices(minDate: d, maxDate: d, frequency: .every10Days) == [0])
    }
    
    @Test func boundaryIndices_allWithinZeroToDayCount() {
        let min = utcDate(year: 2026, month: 1, day: 10)
        let max = utcDate(year: 2027, month: 6, day: 20)
        let count = ScrubTimelineMath.dayCount(minDate: min, maxDate: max)
        for f in BoundaryTickFrequency.allCases {
            let set = ScrubTimelineMath.boundaryIndices(minDate: min, maxDate: max, frequency: f)
            #expect(!set.isEmpty)
            #expect(set.allSatisfy { (0...count).contains($0) })
        }
    }
    
    // MARK: - crossesBoundary edge cases
    
    @Test func crossesBoundary_sameIndexIsFalse() {
        #expect(!ScrubTimelineMath.crossesBoundary(fromIndex: 5, toIndex: 5, boundaryIndices: [5]))
    }
    
    @Test func crossesBoundary_emptySetIsFalse() {
        #expect(!ScrubTimelineMath.crossesBoundary(fromIndex: 0, toIndex: 100, boundaryIndices: []))
    }
    
    @Test func crossesBoundary_catchesBoundaryInsideALongJump() {
        #expect(ScrubTimelineMath.crossesBoundary(fromIndex: 0, toIndex: 1000, boundaryIndices: [500]))
        #expect(ScrubTimelineMath.crossesBoundary(fromIndex: 1000, toIndex: 0, boundaryIndices: [500]))
    }
    
    // MARK: - BoundaryIndexCache
    
    private let min = utcDate(year: 2026, month: 1, day: 1)
    private let max = utcDate(year: 2028, month: 1, day: 1)
    
    @Test func cache_returnsSameValuesAsDirectComputation_forEveryFrequency() {
        for f in BoundaryTickFrequency.allCases {
            let cache = BoundaryIndexCache()
            #expect(cache.indices(minDate: min, maxDate: max, frequency: f)
                    == ScrubTimelineMath.boundaryIndices(minDate: min, maxDate: max, frequency: f))
        }
    }
    
    @Test func cache_repeatedCallsAreStable() {
        let cache = BoundaryIndexCache()
        let first = cache.indices(minDate: min, maxDate: max, frequency: .monthly)
        for _ in 0..<5 { #expect(cache.indices(minDate: min, maxDate: max, frequency: .monthly) == first) }
    }
    
    @Test func cache_invalidatesOnFrequencyMinAndMaxChange() {
        let cache = BoundaryIndexCache()
        let monthly = cache.indices(minDate: min, maxDate: max, frequency: .monthly)
        
        let weekly = cache.indices(minDate: min, maxDate: max, frequency: .weekly)
        #expect(weekly != monthly)
        #expect(weekly == ScrubTimelineMath.boundaryIndices(minDate: min, maxDate: max, frequency: .weekly))
        
        let newMin = min.addingTimeInterval(10 * day)
        #expect(cache.indices(minDate: newMin, maxDate: max, frequency: .weekly)
                == ScrubTimelineMath.boundaryIndices(minDate: newMin, maxDate: max, frequency: .weekly))
        
        let newMax = max.addingTimeInterval(40 * day)
        #expect(cache.indices(minDate: newMin, maxDate: newMax, frequency: .weekly)
                == ScrubTimelineMath.boundaryIndices(minDate: newMin, maxDate: newMax, frequency: .weekly))
    }
    
    @Test func cache_goingBackToAnEarlierKeyRecomputesCorrectly() {
        let cache = BoundaryIndexCache()
        let a = cache.indices(minDate: min, maxDate: max, frequency: .monthly)
        _ = cache.indices(minDate: min, maxDate: max, frequency: .every10Days)
        #expect(cache.indices(minDate: min, maxDate: max, frequency: .monthly) == a)
    }
    
    @Test func cache_instancesAreIndependent() {
        let a = BoundaryIndexCache(), b = BoundaryIndexCache()
        _ = a.indices(minDate: min, maxDate: max, frequency: .weekly)
        #expect(b.indices(minDate: min, maxDate: max, frequency: .monthly)
                == ScrubTimelineMath.boundaryIndices(minDate: min, maxDate: max, frequency: .monthly))
    }
    
    @Test func cache_emptyRange() {
        let cache = BoundaryIndexCache()
        #expect(cache.indices(minDate: max, maxDate: min, frequency: .monthly).isEmpty)
    }
    
    // MARK: - ScrollPhase.isUserDriven
    
    @Test func scrollPhase_isUserDriven() {
        #expect(ScrollPhase.tracking.isUserDriven)
        #expect(ScrollPhase.interacting.isUserDriven)
        #expect(ScrollPhase.decelerating.isUserDriven)
        #expect(!ScrollPhase.idle.isUserDriven)
        #expect(!ScrollPhase.animating.isUserDriven)
    }
    
    // MARK: - BoundaryTickFrequency
    
    @Test func frequency_labelsAndIDsAreUnique() {
        let all = BoundaryTickFrequency.allCases
        #expect(Set(all.map(\.label)).count == all.count)
        #expect(Set(all.map(\.id)).count == all.count)
        #expect(all.allSatisfy { !$0.label.isEmpty })
        #expect(BoundaryTickFrequency.defaultFrequency == .monthly)
    }
}
