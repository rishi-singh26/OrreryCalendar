//
//  DataController.swift
//  Orrery
//
//  Owns the decoded in-memory lookup the UI reads from, and drives computing/caching
//  the packed `PlanetDataStore` blob (spec §4). All SwiftData I/O goes through the
//  background `DataStoreIO` actor; this type is main-actor-isolated and safe for
//  SwiftUI views to observe directly.
//

import Foundation
import SwiftData
import Observation

@MainActor
@Observable
final class DataController {
    static let minRangeYears = 1
    nonisolated static let maxRangeYears = 100
    static let defaultRangeYears = 10
    private static let resumeToleranceDays = 14
    
    private(set) var startDate: Date = UTCDay.todayAsUTCMidnight()
    private(set) var endDate: Date = UTCDay.todayAsUTCMidnight()
    private(set) var dayCount: Int = 0
    private(set) var isComputing = false
    private(set) var isReady = false
    private(set) var lastErrorMessage: String?
    
    private var snapshots: [DaySnapshot] = []
    private var packedDataCache = Data()
    private let io: DataStoreIO
    private var bootstrapTask: Task<Void, Never>?
    
    /// Test seam: when set, the next store rebuilds throw it, to exercise the failure path
    /// (which otherwise needs a disk or compute failure).
    var injectedRebuildError: (any Error)?
    
    /// Years currently covered on each side of today, rounded down — used to render
    /// e.g. "±10 years" in Settings.
    var coveredYears: Int {
        guard isReady else { return 0 }
        let days = (try? UTCDay.dayCount(from: startDate, to: UTCDay.todayAsUTCMidnight())) ?? 0
        return abs(days) / 365
    }
    
    var todayDate: Date { UTCDay.todayAsUTCMidnight() }
    
    /// Whether the cache already spans the largest range, so it can't be extended.
    var isAtMaxRange: Bool { Self.isMaxRange(dayCount: dayCount) }
    
    /// Judged on the cached span rather than its distance from today, which drifts as time
    /// passes. 365-day years leave some slack below the true span of ±`maxRangeYears`.
    nonisolated static func isMaxRange(dayCount: Int) -> Bool {
        dayCount >= maxRangeYears * 2 * 365
    }
    
    init(modelContainer: ModelContainer) {
        self.io = DataStoreIO(container: modelContainer)
    }
    
    // MARK: - Launch
    
    /// Call once at app launch. Loads the cached store if present and its format
    /// version still matches; otherwise computes the default ±10-year range in the
    /// background. Never recomputes an already-valid cached range — a given calendar
    /// date's positions are deterministic and never change.
    ///
    /// Every window calls this from its own `.task`, but the controller is shared, so
    /// only the first call does the work; later calls (including from windows opened
    /// while it's still running) just wait for that same run to finish. The work runs
    /// in its own task so closing the window that started it can't cancel it midway.
    func bootstrap() async {
        if let bootstrapTask {
            await bootstrapTask.value
            return
        }
        let task = Task { await self.performBootstrap() }
        bootstrapTask = task
        await task.value
    }
    
    private func performBootstrap() async {
        do {
            if let snapshot = try await io.loadStore() {
                await apply(snapshot)
                isReady = true
            } else {
                await computeFullRange(years: Self.defaultRangeYears)
            }
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }
    
    /// Detects a range setting that doesn't match what's actually cached — e.g. the app
    /// was terminated mid-extension — and resumes rather than silently under-reporting
    /// the range. Safe to call every launch; a no-op once the cache already covers
    /// `desiredYears`. Call after `bootstrap()` completes.
    func resumeRangeIfNeeded(desiredYears: Int) {
        guard isReady, !isComputing else { return }
        let years = clampedYears(desiredYears)
        let today = UTCDay.todayAsUTCMidnight()
        guard
            let desiredStart = UTCDay.calendar.date(byAdding: .year, value: -years, to: today),
            let desiredEnd = UTCDay.calendar.date(byAdding: .year, value: years, to: today)
                else { return }
        // Both ends are anchored on "today", so the cache naturally falls a few days
        // behind `desiredEnd` as time passes; only a larger shortfall (e.g. an
        // interrupted extension) is worth a recompute.
        let tolerance = Self.resumeToleranceDays
        guard
            let toleratedStart = UTCDay.calendar.date(byAdding: .day, value: tolerance, to: desiredStart),
            let toleratedEnd = UTCDay.calendar.date(byAdding: .day, value: -tolerance, to: desiredEnd)
                else { return }
        if toleratedStart < startDate || toleratedEnd > endDate {
            extendRange(toYears: years)
        }
    }
    
    // MARK: - Lookup
    
    func snapshot(for date: Date) -> DaySnapshot? {
        guard isReady else { return nil }
        let day = UTCDay.midnight(of: date)
        guard
            let offset = try? UTCDay.dayCount(from: startDate, to: day),
            snapshots.indices.contains(offset)
                else { return nil }
        return snapshots[offset]
    }
    
    /// Clamps `date` into the currently cached range (UTC-day-normalized). The scrub
    /// timeline and date picker both route through this so they can never request a
    /// day outside the cache.
    func clampedDate(_ date: Date) -> Date {
        let day = UTCDay.midnight(of: date)
        return min(max(day, startDate), endDate)
    }
    
    // MARK: - Range extension
    
    /// Extends the cached range to ±`years` around today. Computes only the new
    /// sub-range(s) not already covered and splices them onto the existing blob —
    /// never recomputes what's already cached. Never shrinks the cache, even if `years`
    /// is smaller than what's already covered — this exists solely for
    /// `resumeRangeIfNeeded` to backfill a range that's under-covered (e.g. the app was
    /// terminated mid-extension), not to enforce an exact match on every launch: the
    /// cache legitimately drifts a little between the day it was computed and "today",
    /// and that drift isn't a bug worth a background recompute every time the app opens.
    /// For the Settings range control, which does need the cache to exactly match
    /// whatever the user picks (growing or shrinking), use `setRange(toYears:)` instead.
    /// Ignored while a computation is already in flight; the Settings range control
    /// disables itself using `isComputing` so a second one can't be launched from the
    /// UI, and this guard backstops that.
    ///
    /// Returns the task doing the work, or `nil` if nothing was started.
    @discardableResult
    func extendRange(toYears years: Int) -> Task<Void, Never>? {
        guard !isComputing else { return nil }
        let years = clampedYears(years)
        let today = UTCDay.todayAsUTCMidnight()
        guard
            let requestedStart = UTCDay.calendar.date(byAdding: .year, value: -years, to: today),
            let requestedEnd = UTCDay.calendar.date(byAdding: .year, value: years, to: today)
                else { return nil }
        
        guard isReady else {
            return startComputing { await $0.computeFullRange(start: requestedStart, end: requestedEnd) }
        }
        
        let newStart = min(requestedStart, startDate)
        let newEnd = max(requestedEnd, endDate)
        guard newStart < startDate || newEnd > endDate else { return nil } // already fully covered
        
        return startComputing { await $0.reconcile(newStart: newStart, newEnd: newEnd) }
    }
    
    /// Sets the cached range to exactly ±`years` around today — growing it (like
    /// `extendRange`) or, unlike `extendRange`, shrinking it and trimming the surplus
    /// out of the cache/SwiftData store when `years` is smaller than what's currently
    /// covered. This is what the Settings range picker and its Retry button call, since
    /// "currently cached" in Settings is meant to always reflect the selected preset.
    /// Ignored while a computation is already in flight (see `extendRange`).
    ///
    /// Returns the task doing the work — it finishes once the range has been updated (or
    /// the update failed, see `lastErrorMessage`) and `isComputing` has cleared — or `nil`
    /// if nothing was started, so callers can follow up on completion.
    @discardableResult
    func setRange(toYears years: Int) -> Task<Void, Never>? {
        guard !isComputing else { return nil }
        let years = clampedYears(years)
        let today = UTCDay.todayAsUTCMidnight()
        guard
            let requestedStart = UTCDay.calendar.date(byAdding: .year, value: -years, to: today),
            let requestedEnd = UTCDay.calendar.date(byAdding: .year, value: years, to: today)
                else { return nil }
        
        guard isReady else {
            return startComputing { await $0.computeFullRange(start: requestedStart, end: requestedEnd) }
        }
        
        guard requestedStart != startDate || requestedEnd != endDate else { return nil } // already exactly this range
        
        return startComputing { await $0.reconcile(newStart: requestedStart, newEnd: requestedEnd) }
    }
    
    private func clampedYears(_ years: Int) -> Int {
        min(max(years, Self.minRangeYears), Self.maxRangeYears)
    }
    
    /// Marks the controller busy before creating the task. A task doesn't start until the
    /// caller suspends, so setting `isComputing` inside it would let a second range change
    /// slip past the guard and run alongside the first.
    @discardableResult
    private func startComputing(_ work: @escaping @MainActor (DataController) async -> Void) -> Task<Void, Never> {
        isComputing = true
        return Task { await work(self) }
    }
    
    /// Delays clearing `isComputing` by 2s so the UI's computing indicator stays visible
    /// long enough for the user to perceive it, even when the computation itself is fast.
    private func finishComputing() async {
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        isComputing = false
    }
    
    private func computeFullRange(years: Int) async {
        let today = UTCDay.todayAsUTCMidnight()
        guard
            let start = UTCDay.calendar.date(byAdding: .year, value: -years, to: today),
            let end = UTCDay.calendar.date(byAdding: .year, value: years, to: today)
                else { return }
        await computeFullRange(start: start, end: end)
    }
    
    private func computeFullRange(start: Date, end: Date) async {
        isComputing = true
        lastErrorMessage = nil
        do {
            try await rebuildStore(from: start, through: end, reusing: nil)
            isReady = true
        } catch {
            // Disk-write / compute failure: keep whatever was previously cached (untouched,
            // since the store is only ever replaced atomically) and surface for a retry
            // affordance in Settings rather than crashing or discarding data.
            lastErrorMessage = error.localizedDescription
        }
        await finishComputing()
    }
    
    /// Changes the cached range to `newStart...newEnd`, growing or shrinking it. Only the
    /// days that aren't cached yet are computed.
    private func reconcile(newStart: Date, newEnd: Date) async {
        isComputing = true
        lastErrorMessage = nil
        let cached = PackedPlanetData.Cached(startDate: startDate, endDate: endDate, dayCount: dayCount, data: packedDataCache)
        do {
            try await rebuildStore(from: newStart, through: newEnd, reusing: cached)
        } catch {
            lastErrorMessage = error.localizedDescription
        }
        await finishComputing()
    }
    
    /// Assembles the blob for `start...end` off the main actor, persists it, then publishes it.
    private func rebuildStore(from start: Date, through end: Date, reusing cached: PackedPlanetData.Cached?) async throws {
        if let injectedRebuildError { throw injectedRebuildError }
        let packed = try await Task.detached(priority: .userInitiated) {
            try PackedPlanetData.assemble(from: start, through: end, reusing: cached)
        }.value
        let count = try UTCDay.dayCount(from: start, to: end) + 1
        try await io.replaceStore(startDate: start, endDate: end, dayCount: count, packedData: packed)
        await apply(StoreSnapshot(
            startDate: start, endDate: end, dayCount: count,
            bodies: PlanetEngineClient.bodyNames, bytesPerDay: PlanetEngineClient.bytesPerDay,
            distanceScale: PlanetEngineClient.distanceScale, angleScale: PlanetEngineClient.angleScale,
            moonPhaseScale: PlanetEngineClient.moonPhaseScale, packedData: packed,
            formatVersion: PlanetDataStore.currentFormatVersion
        ))
    }
    
    private func apply(_ snapshot: StoreSnapshot) async {
        // Decode before publishing anything, so `snapshot(for:)` never sees the new
        // `startDate` paired with the previous range's `snapshots` array.
        let decoded = await Task.detached(priority: .userInitiated) {
            PackedPlanetData.decode(snapshot)
        }.value
        startDate = snapshot.startDate
        endDate = snapshot.endDate
        dayCount = snapshot.dayCount
        packedDataCache = snapshot.packedData
        snapshots = decoded
    }
}
