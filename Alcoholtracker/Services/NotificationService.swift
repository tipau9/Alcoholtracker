import Foundation
import UserNotifications

// MARK: - NotificationService
//
// Schedules local notifications for "sober again" and "below your warning
// threshold". Times come from BACCalculator.hoursUntilBAC, which accounts for
// drinks still in absorption. Rescheduled on every drink change; both
// notifications are cancelled and recreated so they never fire stale.

enum NotificationService {

    static let enabledKey = "notifySobrietyEnabled"

    private static let soberID = "promille.notify.sober"
    private static let driveID = "promille.notify.driveReady"

    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: enabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    /// True when notifications may be delivered (asks the user on first call).
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        @unknown default:
            return false
        }
    }

    static func cancelAll() {
        // A morning check can be pending for tonight and for last night.
        let today = Calendar.current.logicalDay(for: Date())
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today) ?? today
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [
            soberID, driveID,
            HangoverLog.morningCheckID(forKey: HangoverLog.key(forDay: today)),
            HangoverLog.morningCheckID(forKey: HangoverLog.key(forDay: yesterday)),
        ])
    }

    // MARK: Morning check

    // nonisolated: read by MorningCheckResponder off the main actor.
    nonisolated static let morningCheckCategory = "promille.morningCheck"

    /// Plans "Wie geht's dir heute?" for the morning after this logical day, or
    /// withdraws it (fewer than two alcoholic drinks, already answered,
    /// notifications off). Fires at the latest of 10:00 the next calendar day,
    /// sober plus 30 min, and last drink plus 6 h: always after the next 06:00
    /// day change, so a reschedule on the following day never re-adds it.
    static func rescheduleMorningCheck(day: Date, night: HangoverNight?, soberInHours: Double?) async {
        let center = UNUserNotificationCenter.current()
        let dayKey = HangoverLog.key(forDay: day)
        let id = HangoverLog.morningCheckID(forKey: dayKey)
        center.removePendingNotificationRequests(withIdentifiers: [id])

        guard isEnabled, let night, night.drinksCount >= 2 else { return }
        let settings = await center.notificationSettings()
        // Checked after the await: meanwhile a newer change may have cancelled
        // this one, the switch may be off or the question answered.
        guard isEnabled, !Task.isCancelled, HangoverLog.allEntries[dayKey] == nil else { return }
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: break
        default: return
        }

        let now = Date()
        let cal = Calendar.current
        let nextDay = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: day)) ?? day
        let tenOClock = cal.date(bySettingHour: 10, minute: 0, second: 0, of: nextDay)
            ?? nextDay.addingTimeInterval(10 * 3600)
        var fire = max(tenOClock, night.lastDrink.addingTimeInterval(6 * 3600))
        if let soberInHours {
            fire = max(fire, now.addingTimeInterval(soberInHours * 3600 + 30 * 60))
        }

        let content = UNMutableNotificationContent()
        content.title = "Wie geht's dir heute?"
        content.body = "Gedrückt halten und direkt antworten. Daraus lernt deine Kater-Prognose."
        content.sound = .default
        content.categoryIdentifier = morningCheckCategory
        content.userInfo = ["day": dayKey]
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(60, fire.timeIntervalSince(now)),
            repeats: false
        )
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    // Fires an immediate local notification (friend SOS / friend high BAC).
    // Best-effort: silently does nothing if notifications are not authorized.
    static func notifyNow(id: String, title: String, body: String) async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: break
        default: return
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        // nil trigger delivers right away.
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    @MainActor
    static func reschedule(
        drinks: [Drink],
        profile: UserProfile,
        stomachStatus: StomachStatus,
        vomitTimes: [Date] = [],
        mealEvents: [MealEventValue] = []
    ) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [soberID, driveID])

        guard isEnabled else { return }

        // Safety-relevant times honour the "Konservativ rechnen" switch (or the
        // app-wide one), matching the Fahrbereit/Nüchtern timers in the Safety tab.
        let input = BACProjectionInput(
            drinks: drinks,
            profile: profile,
            stomachStatus: stomachStatus,
            conservative: profile.conservativeForSafety,
            vomitTimes: vomitTimes,
            mealEvents: mealEvents
        )
        // Worked out before the await: a drink deleted during it must not be read.
        let tipsy = profile.tipsyThreshold
        let warning = profile.warningThreshold
        let soberIn = input.hoursUntil(tipsy)
        let driveIn = input.hoursUntil(warning)

        let settings = await center.notificationSettings()
        // A newer change cancelled this one, or the switch is off by now.
        guard isEnabled, !Task.isCancelled else { return }
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: break
        default: return
        }

        // Sober notification
        if let hours = soberIn, hours > 0.05 {
            schedule(
                id: soberID,
                after: hours * 3600,
                title: "Wieder nüchtern",
                body: "Dein Promillewert liegt jetzt rechnerisch bei unter \(promilleString(tipsy)) ‰. Schätzung, kein Messwert.",
                center: center
            )
        }

        // Drive-ready notification. `hoursUntil` handles still-rising absorption:
        // it returns a future crossing if this drink will rise above the threshold.
        if let hours = driveIn, hours > 0.05 {
            schedule(
                id: driveID,
                after: hours * 3600,
                title: "Unter deiner Warnschwelle",
                body: "Dein Wert liegt jetzt rechnerisch unter \(promilleString(warning)) ‰. Keine Garantie für Fahrtauglichkeit.",
                center: center
            )
        }
    }

    private static func schedule(
        id: String,
        after seconds: TimeInterval,
        title: String,
        body: String,
        center: UNUserNotificationCenter
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(60, seconds),
            repeats: false
        )
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    private static func promilleString(_ value: Double) -> String {
        String(format: "%.2f", value).replacingOccurrences(of: ".", with: ",")
    }
}

// MARK: - Morning check answers

/// Receives the answer buttons of the morning check. The actions run without
/// opening the app, so this only writes HangoverLog (UserDefaults). Set as the
/// notification center delegate at launch, before a background launch for an
/// action is handled.
nonisolated final class MorningCheckResponder: NSObject, UNUserNotificationCenterDelegate, Sendable {

    static let shared = MorningCheckResponder()

    static func install() {
        let actions = MorningFeeling.allCases.map {
            UNNotificationAction(identifier: "feeling.\($0.rawValue)", title: "\($0.emoji) \($0.label)", options: [])
        }
        let category = UNNotificationCategory(
            identifier: NotificationService.morningCheckCategory,
            actions: actions,
            intentIdentifiers: [],
            options: []
        )
        let center = UNUserNotificationCenter.current()
        center.setNotificationCategories([category])
        center.delegate = shared
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let content = response.notification.request.content
        if content.categoryIdentifier == NotificationService.morningCheckCategory,
           response.actionIdentifier.hasPrefix("feeling."),
           let raw = Int(response.actionIdentifier.dropFirst("feeling.".count)),
           let feeling = MorningFeeling(rawValue: raw),
           let dayKey = content.userInfo["day"] as? String {
            HangoverLog.record(feeling, dayKey: dayKey)
        }
        completionHandler()
    }

    // Without a delegate, notifications arriving while the app is open stay
    // silent; keep it that way for every other notification of the app.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([])
    }
}
