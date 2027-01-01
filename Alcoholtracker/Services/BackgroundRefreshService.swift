import BackgroundTasks
import UIKit
import WidgetKit

// MARK: - BackgroundRefreshService
// Registers and schedules BGTask identifiers.
// Info.plist must contain BGTaskSchedulerPermittedIdentifiers with both IDs below.
// See: Alcoholtracker-Info.plist > BGTaskSchedulerPermittedIdentifiers

enum BackgroundRefreshService {
    static let widgetRefreshTaskID = "de.tipau.Promille.widgetRefresh"
    static let supabaseSyncTaskID  = "de.tipau.Promille.supabaseSync"

    // Set by the app at startup to the live OfflineSyncService flush. The BG
    // task reuses the running instance instead of rebuilding a ModelContainer.
    nonisolated(unsafe) static var onSupabaseSync: (@Sendable () async -> Void)?

    // MARK: Registration (call once at app startup, before any scene is active)

    // using: .main because the handlers are main-actor code; nil would run them
    // on a background queue.
    static func registerTasks() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: widgetRefreshTaskID, using: .main) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handleWidgetRefresh(task: refreshTask)
        }
        BGTaskScheduler.shared.register(forTaskWithIdentifier: supabaseSyncTaskID, using: .main) { task in
            guard let processingTask = task as? BGProcessingTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handleSupabaseSync(task: processingTask)
        }
    }

    // MARK: Scheduling

    static func scheduleWidgetRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: widgetRefreshTaskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func scheduleSupabaseSync() {
        let request = BGProcessingTaskRequest(identifier: supabaseSyncTaskID)
        request.requiresNetworkConnectivity = true
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    // MARK: Handlers
    //
    // Each task is completed once: by the work, or on expiration, which cancels
    // the work first. Expiration does not wait for the cancelled work, because a
    // shared token refresh deliberately runs on and iOS allows only seconds.

    private static func handleWidgetRefresh(task: BGAppRefreshTask) {
        scheduleWidgetRefresh()
        WidgetCenter.shared.reloadAllTimelines()
        let work = Task {
            await LiveActivityService.shared.refreshFromSharedCurve()
            if !Task.isCancelled { task.setTaskCompleted(success: true) }
        }
        task.expirationHandler = {
            work.cancel()
            task.setTaskCompleted(success: false)
        }
    }

    private static func handleSupabaseSync(task: BGProcessingTask) {
        scheduleSupabaseSync()
        // Actually flush the offline queue (publishBAC / leaveJam / updateSharing)
        // instead of relying solely on the in-app network monitor.
        let work = Task {
            await onSupabaseSync?()
            if !Task.isCancelled { task.setTaskCompleted(success: true) }
        }
        task.expirationHandler = {
            work.cancel()
            task.setTaskCompleted(success: false)
        }
    }
}

// MARK: - BackgroundTime

/// Time to finish work the user does not wait for. iOS suspends the app seconds
/// after it leaves the screen; until `end()` it gets a while longer.
@MainActor
final class BackgroundTime {
    private var id = UIBackgroundTaskIdentifier.invalid

    init(_ name: String) {
        // Not ending it when the time is up would get the app killed.
        id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            self?.end()
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
