//
//  MoonSizeScrubberTests.swift
//  OrreryTests
//
//  The Moon-size scrubber's value ↔ tick-index mapping and the size multiplier it drives.
//

import CoreGraphics
import Testing
@testable import Orrery

@MainActor
struct MoonSizeScrubberTests {
    private let tickCount = 30 // what `MoonSizeScrubberNotch` uses

    // MARK: - VerticalScrubber index mapping

    @Test func displayIndex_bottomIsLastTick_topIsFirstTick() {
        #expect(VerticalScrubber.displayIndex(forValue: 0, tickCount: tickCount) == tickCount - 1)
        #expect(VerticalScrubber.displayIndex(forValue: 1, tickCount: tickCount) == 0)
    }

    @Test func displayIndex_midpointLandsNearMiddle() {
        let index = VerticalScrubber.displayIndex(forValue: 0.5, tickCount: tickCount)
        #expect(abs(index - (tickCount - 1) / 2) <= 1)
    }

    @Test func displayIndex_clampsOutOfRangeValues() {
        #expect(VerticalScrubber.displayIndex(forValue: -3, tickCount: tickCount) == tickCount - 1)
        #expect(VerticalScrubber.displayIndex(forValue: 7, tickCount: tickCount) == 0)
    }

    @Test func value_forEndIndices() {
        #expect(VerticalScrubber.value(forDisplayIndex: 0, tickCount: tickCount) == 1)
        #expect(VerticalScrubber.value(forDisplayIndex: tickCount - 1, tickCount: tickCount) == 0)
    }

    @Test func mapping_roundTripsForEveryTick() {
        for index in 0..<tickCount {
            let value = VerticalScrubber.value(forDisplayIndex: index, tickCount: tickCount)
            #expect((0...1).contains(value))
            #expect(VerticalScrubber.displayIndex(forValue: value, tickCount: tickCount) == index)
        }
    }

    @Test func value_decreasesAsIndexIncreases() {
        let values = (0..<tickCount).map { VerticalScrubber.value(forDisplayIndex: $0, tickCount: tickCount) }
        #expect(values == values.sorted(by: >))
    }

    @Test func degenerateTickCountDoesNotCrash() {
        #expect(VerticalScrubber.displayIndex(forValue: 1, tickCount: 1) == 0)
        #expect(VerticalScrubber.value(forDisplayIndex: 0, tickCount: 1) == 1)
    }

    // MARK: - Size multiplier

    @Test func multiplier_endpointsAndDefault() {
        let viewModel = ContentViewModel()
        #expect(viewModel.moonSizeMultiplier(forScrub: 0) == 0.75)
        #expect(viewModel.moonSizeMultiplier(forScrub: 0.5) == 1.0)
        #expect(viewModel.moonSizeMultiplier(forScrub: 1) == 1.25)
    }

    @Test func multiplier_isMonotonic() {
        let viewModel = ContentViewModel()
        let multipliers = stride(from: 0.0, through: 1.0, by: 0.1).map { viewModel.moonSizeMultiplier(forScrub: $0) }
        #expect(multipliers == multipliers.sorted())
    }

    @Test func multiplier_everyTickStaysWithinRange() {
        let viewModel = ContentViewModel()
        for index in 0..<tickCount {
            let value = VerticalScrubber.value(forDisplayIndex: index, tickCount: tickCount)
            let multiplier = viewModel.moonSizeMultiplier(forScrub: Double(value))
            #expect((0.75...1.25).contains(multiplier))
        }
    }

    @Test func scrubberAndStorageKeysStayStable() {
        #expect(AppStorageKeys.moonSizeScrub == "moonSizeScrub")
    }
}
