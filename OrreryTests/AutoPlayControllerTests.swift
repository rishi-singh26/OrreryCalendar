//
//  AutoPlayControllerTests.swift
//  OrreryTests
//
//  Exercises the timed playback loop of `AutoPlayController` in real time. Rates are
//  chosen so each test finishes in well under a second.
//

import Testing
import Foundation
@testable import Orrery

@MainActor
struct AutoPlayControllerTests {
    private final class Recorder {
        var date: Date
        var applyCount = 0
        var edges: [AutoPlayDirection] = []
        init(_ date: Date) { self.date = date }
    }
    
    private let lo = UTCDay.calendar.date(from: DateComponents(year: 2000, month: 1, day: 1))!
    private let hi = UTCDay.calendar.date(from: DateComponents(year: 2050, month: 1, day: 1))!
    
    private func day(_ offset: Int, from date: Date) -> Date {
        UTCDay.calendar.date(byAdding: .day, value: offset, to: date)!
    }
    
    private func makeController(
        _ recorder: Recorder, rate: AutoPlayRate, direction: AutoPlayDirection = .forward
    ) -> AutoPlayController {
        let controller = AutoPlayController()
        controller.rate = rate
        controller.direction = direction
        controller.onReachedEdge = { recorder.edges.append($0) }
        return controller
    }
    
    private func play(_ controller: AutoPlayController, _ recorder: Recorder) {
        controller.start(
            currentDate: { recorder.date },
            range: { self.lo...self.hi },
            apply: { recorder.date = $0; recorder.applyCount += 1 }
        )
    }
    
    /// Polls until `condition` holds or `timeout` elapses; returns whether it held. The generous
    /// timeout only matters when other suites keep the main actor busy; passing runs exit early.
    private func wait(timeout: Duration = .seconds(30), until condition: () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + timeout
        while !condition() {
            if ContinuousClock.now >= deadline { return false }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return true
    }
    
    @Test func advancesForwardWhilePlaying() async {
        let start = day(0, from: lo).addingTimeInterval(86400 * 1000)
        let recorder = Recorder(start)
        let controller = makeController(recorder, rate: .day6)
        play(controller, recorder)
        #expect(controller.isPlaying)
        #expect(await wait { recorder.date > start })
        controller.stop()
        #expect(recorder.date > start)
        #expect(recorder.edges.isEmpty)
    }
    
    @Test func advancesBackwardWhenDirectionIsBackward() async {
        let start = day(1000, from: lo)
        let recorder = Recorder(start)
        let controller = makeController(recorder, rate: .day6, direction: .backward)
        play(controller, recorder)
        #expect(await wait { recorder.date < start })
        controller.stop()
        #expect(recorder.date < start)
    }
    
    @Test func stopsAndNotifiesAtForwardEdge() async {
        let recorder = Recorder(day(-2, from: hi))
        let controller = makeController(recorder, rate: .week3)
        play(controller, recorder)
        #expect(await wait { !controller.isPlaying })
        #expect(recorder.date == hi)
        #expect(recorder.edges == [.forward])
    }
    
    @Test func stopsAndNotifiesAtBackwardEdge() async {
        let recorder = Recorder(day(2, from: lo))
        let controller = makeController(recorder, rate: .week3, direction: .backward)
        play(controller, recorder)
        #expect(await wait { !controller.isPlaying })
        #expect(recorder.date == lo)
        #expect(recorder.edges == [.backward])
    }
    
    @Test func manualStopHaltsUpdatesWithoutEdgeCallback() async {
        let recorder = Recorder(day(1000, from: lo))
        let controller = makeController(recorder, rate: .day6)
        play(controller, recorder)
        #expect(await wait { recorder.applyCount > 0 })
        controller.stop()
        #expect(!controller.isPlaying)
        let countAtStop = recorder.applyCount
        try? await Task.sleep(for: .milliseconds(400))
        #expect(recorder.applyCount == countAtStop)
        #expect(recorder.edges.isEmpty)
    }
    
    @Test func toggleStartsThenStops() {
        let recorder = Recorder(day(1000, from: lo))
        let controller = makeController(recorder, rate: .day1)
        let args: (() -> Date, () -> ClosedRange<Date>, (Date) -> Void) = (
            { recorder.date }, { self.lo...self.hi }, { recorder.date = $0 }
        )
        controller.toggle(currentDate: args.0, range: args.1, apply: args.2)
        #expect(controller.isPlaying)
        controller.toggle(currentDate: args.0, range: args.1, apply: args.2)
        #expect(!controller.isPlaying)
    }
    
    @Test func rateChangeWhilePlayingTakesEffectImmediately() async {
        // 40 days from the edge: at 1 day/sec this would take ~40s, so reaching it within
        // the timeout proves the new rate was picked up mid-playback.
        let recorder = Recorder(day(-40, from: hi))
        let controller = makeController(recorder, rate: .day1)
        play(controller, recorder)
        controller.rate = .month2
        #expect(await wait { !controller.isPlaying })
        #expect(recorder.date == hi)
        #expect(recorder.edges == [.forward])
    }
    
    @Test func directionChangeWhilePlayingReversesMovement() async {
        let start = day(1000, from: lo)
        let recorder = Recorder(start)
        let controller = makeController(recorder, rate: .day6)
        play(controller, recorder)
        #expect(await wait { recorder.date > start })
        controller.direction = .backward
        let peak = recorder.date
        #expect(await wait { recorder.date < peak })
        controller.stop()
    }
    
    @Test func restartingReplacesThePreviousRun() async {
        let recorder = Recorder(day(1000, from: lo))
        let controller = makeController(recorder, rate: .day6)
        play(controller, recorder)
        play(controller, recorder)
        controller.stop()
        let countAtStop = recorder.applyCount
        try? await Task.sleep(for: .milliseconds(300))
        #expect(recorder.applyCount == countAtStop)
    }
}
