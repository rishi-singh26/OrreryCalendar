//
//  DateRangeUpdateTests.swift
//  OrreryTests
//
//  The notifications shown while the cached date range changes in Settings: "Computing…"
//  while it runs, replaced by a result notification once it finishes.
//

import Testing
import Foundation
@testable import Orrery

@MainActor
struct DateRangeUpdateTests {
    /// Its own instance, so other suites using the shared one can't interfere.
    private let notifications = InAppNotificationManager()
    
    private func makeReady() async throws -> DataController {
        let controller = DataController(modelContainer: try ModelContainerFactory.make(inMemory: true))
        await controller.bootstrap()
        try #require(controller.isReady)
        return controller
    }
    
    private func messages() -> [String?] {
        notifications.notificationQueue.map(\.message)
    }
    
    @Test func computingNotificationShowsUntilDoneThenSuccessReplacesIt() async throws {
        let controller = try await makeReady()
        
        let task = DateRangeUpdate.start(years: 2, dataController: controller, notifications: notifications)
        try #require(task != nil)
        #expect(messages() == [DateRangeUpdate.computingMessage])
        #expect(notifications.notificationQueue.first?.type == .info)
        #expect(notifications.notificationQueue.first?.autoDismiss == false)
        
        await task?.value
        #expect(messages() == [DateRangeUpdate.successMessage(years: 2)])
        #expect(notifications.notificationQueue.first?.type == .success)
        #expect(notifications.notificationQueue.first?.autoDismiss == true)
    }
    
    @Test func nothingIsShownWhenTheRangeIsAlreadyCached() async throws {
        let controller = try await makeReady()
        
        #expect(DateRangeUpdate.start(years: controller.coveredYears, dataController: controller, notifications: notifications) == nil)
        #expect(messages().isEmpty)
    }
    
    @Test func nothingIsShownForAChangeIgnoredWhileAnotherRuns() async throws {
        let controller = try await makeReady()
        
        let first = DateRangeUpdate.start(years: 20, dataController: controller, notifications: notifications)
        #expect(DateRangeUpdate.start(years: 5, dataController: controller, notifications: notifications) == nil)
        #expect(messages() == [DateRangeUpdate.computingMessage])
        
        await first?.value
        #expect(messages() == [DateRangeUpdate.successMessage(years: 20)])
    }
    
    @Test func failureReplacesComputingWithErrorAndKeepsTheOldRange() async throws {
        let controller = try await makeReady()
        let oldStart = controller.startDate
        let oldEnd = controller.endDate
        struct Boom: Error {}
        controller.injectedRebuildError = Boom()
        
        let task = DateRangeUpdate.start(years: 2, dataController: controller, notifications: notifications)
        try #require(task != nil)
        #expect(messages() == [DateRangeUpdate.computingMessage])
        
        await task?.value
        #expect(controller.lastErrorMessage != nil)
        #expect(messages() == [DateRangeUpdate.errorMessage])
        #expect(notifications.notificationQueue.first?.type == .error)
        #expect(notifications.notificationQueue.first?.autoDismiss == true)
        #expect(controller.startDate == oldStart)
        #expect(controller.endDate == oldEnd)
        #expect(!controller.isComputing)
    }
    
    @Test func retryAfterFailureSucceedsAndClearsTheError() async throws {
        let controller = try await makeReady()
        struct Boom: Error {}
        controller.injectedRebuildError = Boom()
        await DateRangeUpdate.start(years: 2, dataController: controller, notifications: notifications)?.value
        
        controller.injectedRebuildError = nil
        notifications.notificationQueue.removeAll()
        await DateRangeUpdate.start(years: 2, dataController: controller, notifications: notifications)?.value
        #expect(controller.lastErrorMessage == nil)
        #expect(messages() == [DateRangeUpdate.successMessage(years: 2)])
    }
}
