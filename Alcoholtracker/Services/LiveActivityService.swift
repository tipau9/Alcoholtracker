import ActivityKit
import Foundation

@MainActor
final class LiveActivityService {
    static let shared = LiveActivityService()
    private init() {
        // Water logged in the app, the widget or the Lock Screen shows up on
        // the Live Activity's water button.
        NotificationCenter.default.addObserver(forName: WaterLog.didChange, object: nil, queue: .main) { _ in
            Task { @MainActor in await LiveActivityService.shared.reflectQueued() }
        }
    }

    // The last update sent; reflectQueued waits for it, so it never reads a
    // state that a newer BAC is still on its way to replace.
    private var pendingUpdate: Task<Void, Never>?

    private var activeActivity: Activity<PromilleActivityAttributes>? {
        Activity<PromilleActivityAttributes>.activities.first { $0.activityState == .active }
    }

    /// Drink and water counts including entries still queued from the Lock
    /// Screen, so a tap there shows at once even before the app imports it.
    func reflectQueued() async {
        await pendingUpdate?.value
        guard let activity = activeActivity else { return }
        var state = activity.content.state
        let logged = SharedStateStore.readSession().drinks.filter { $0.abv > 0 }.count
        let queued = SharedStateStore.readPendingDrinks().filter { $0.abv > 0 }.count
        state.drinkCount = logged + queued
        state.waterGlasses = WaterLog.glassesToday() + SharedStateStore.pendingWaterGlasses()
        guard state != activity.content.state else { return }
        await activity.update(ActivityContent(state: state, staleDate: activity.content.staleDate))
    }

    func syncActivity(bac: Double, eliminationRate: Double, drinkCount: Int, soberThreshold: Double = 0.01, warningThreshold: Double = 0.5, drivingLimit: Double = 0.5, soberAt: Date? = nil, driveReadyAt: Date? = nil) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        if bac <= soberThreshold {
            endAll()
            return
        }

        let state = PromilleActivityAttributes.ContentState(
            bac: bac,
            eliminationRate: eliminationRate,
            lastUpdated: Date(),
            drinkCount: drinkCount,
            warningThreshold: warningThreshold,
            drivingLimit: drivingLimit,
            soberAt: soberAt,
            driveReadyAt: driveReadyAt,
            waterGlasses: WaterLog.glassesToday() + SharedStateStore.pendingWaterGlasses()
        )
        // Stale at the engine's sober time: from then on the view reads the
        // shared curve instead of this snapshot. Linear fallback, capped at 12 h.
        let hoursToSober = eliminationRate > 0
            ? AlcoholKinetics.hoursUntilThreshold(peakBAC: bac, threshold: 0.001, beta: eliminationRate)
            : 6.0
        let linearSober = Date().addingTimeInterval(hoursToSober * 3600 + 600)
        let content = ActivityContent(
            state: state,
            staleDate: min(soberAt ?? linearSober, Date().addingTimeInterval(43_200))
        )

        let active = Activity<PromilleActivityAttributes>.activities
            .first(where: { $0.activityState == .active })

        if let active {
            pendingUpdate = Task { await active.update(content) }
        } else {
            pendingUpdate = Task {
                for old in Activity<PromilleActivityAttributes>.activities {
                    await old.end(nil, dismissalPolicy: .immediate)
                }
                do {
                    _ = try Activity.request(
                        attributes: PromilleActivityAttributes(),
                        content: content,
                        pushType: nil
                    )
                } catch { /* denied or unsupported, fail silently */ }
            }
        }
    }

    func endAll() {
        pendingUpdate = Task {
            for activity in Activity<PromilleActivityAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    /// Background refresh: moves the number on along the curve the app last
    /// wrote, so a locked phone doesn't keep showing the BAC from when the app
    /// was closed. Ends the activity once the user is below the sober threshold.
    func refreshFromSharedCurve() async {
        // Drinks added from the Lock Screen or the Live Activity are not in the
        // curve until the app imports them: keep the last app value until then
        // rather than showing too low a BAC or ending the activity.
        guard SharedStateStore.readPendingDrinks().isEmpty else { return }
        guard let activity = Activity<PromilleActivityAttributes>.activities
            .first(where: { $0.activityState == .active }) else { return }
        var state = activity.content.state
        guard let bac = SharedStateStore.curveBAC(at: Date(), eliminationRate: state.eliminationRate) else { return }
        if bac <= SharedStateStore.readStatusConfig().tipsyThreshold {
            await activity.end(nil, dismissalPolicy: .immediate)
            return
        }
        state.bac = bac
        state.lastUpdated = Date()
        await activity.update(ActivityContent(state: state, staleDate: activity.content.staleDate))
    }
}
