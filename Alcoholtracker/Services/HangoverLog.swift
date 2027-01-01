import Foundation
import UserNotifications

// MARK: - Morning check
//
// "Wie geht's dir heute?": the user's own answer the morning after, stored per
// logical day (06:00 boundary, keyed like WaterLog) together with the forecast
// score of that night. The difference between what they felt and what was
// predicted becomes a personal correction of the hangover forecast.
//
// UserDefaults, not SwiftData: the answer can come from a notification action
// while the app runs in the background. Synced inside the account backup
// (AccountBackup.hangoverLog), cleared on account switch.

nonisolated enum MorningFeeling: Int, CaseIterable, Codable {
    case fit = 0
    case slight = 1
    case hungover = 2
    case awful = 3

    var label: String {
        switch self {
        case .fit:      return "Topfit"
        case .slight:   return "Leicht angeschlagen"
        case .hungover: return "Verkatert"
        case .awful:    return "Richtig übel"
        }
    }

    var emoji: String {
        switch self {
        case .fit:      return "😎"
        case .slight:   return "🙂"
        case .hungover: return "🤕"
        case .awful:    return "🤢"
        }
    }

    /// Forecast score this answer stands for: the middle of the matching
    /// HangoverPredictor tier ("Richtig übel" sits between "hart" and "sehr schwer").
    var score: Double {
        switch self {
        case .fit:      return 0.6
        case .slight:   return 1.6
        case .hungover: return 2.5
        case .awful:    return 4.4
        }
    }
}

/// What the forecast knew about one night, without water: water logged after
/// the last drink still counts, so the score is computed when the user answers.
nonisolated struct HangoverNight: Codable, Equatable {
    var peakBAC: Double
    var durationHours: Double
    var drinksCount: Int
    var lastDrink: Date
}

nonisolated enum HangoverLog {

    struct Entry: Codable, Equatable {
        var feeling: Int
        /// Uncorrected forecast score for that night; nil when the night was
        /// unknown (then the answer is shown but not learned from).
        var score: Double?

        var morningFeeling: MorningFeeling? { MorningFeeling(rawValue: feeling) }
    }

    private static let entriesKey = "hangoverLog_v1"
    private static let nightsKey = "hangoverNights_v1"

    // Held from reading to writing back: an answer from the notification can
    // arrive on another thread while a sync merges, and one would be lost.
    private static let lock = NSLock()

    // MARK: Storage

    private static func load<T: Decodable>(_ key: String) -> [String: T] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let value = try? JSONDecoder().decode([String: T].self, from: data) else { return [:] }
        return value
    }

    private static func store<T: Encodable>(_ value: [String: T], _ key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    /// Every answer, keyed "YYYY-MM-DD" (logical day). Account backup reads this.
    static var allEntries: [String: Entry] { load(entriesKey) }

    static func key(forDay day: Date) -> String { WaterLog.key(forDay: day) }

    static func entry(forDay day: Date) -> Entry? { allEntries[key(forDay: day)] }

    // MARK: Nights

    /// Remembers the forecast inputs of a night, so an answer from the
    /// notification (no database there) is learned from the same numbers.
    static func rememberNight(_ night: HangoverNight, forDay day: Date) {
        // Only the last few nights can still be answered from a notification.
        let cutoff = key(forDay: Date().addingTimeInterval(-7 * 86400))
        lock.withLock {
            var nights: [String: HangoverNight] = load(nightsKey)
            nights[key(forDay: day)] = night
            store(nights.filter { $0.key >= cutoff }, nightsKey)
        }
    }

    static func night(forKey dayKey: String) -> HangoverNight? {
        let nights: [String: HangoverNight] = load(nightsKey)
        return nights[dayKey]
    }

    // MARK: Answers

    static func record(_ feeling: MorningFeeling, forDay day: Date, night: HangoverNight?) {
        record(feeling, dayKey: key(forDay: day), night: night)
    }

    /// Stores the answer with the forecast score of that night (the given night,
    /// else the remembered one) and withdraws that night's notification.
    static func record(_ feeling: MorningFeeling, dayKey: String, night: HangoverNight? = nil) {
        let score = (night ?? self.night(forKey: dayKey)).map { n in
            let water = WaterLog.loggedGlasses(forKey: dayKey).map(Double.init)
                ?? Double(n.drinksCount) / 2.0
            return HangoverPredictor.score(
                peakBAC: n.peakBAC,
                durationHours: n.durationHours,
                waterGlasses: water,
                drinksCount: n.drinksCount
            )
        }
        lock.withLock {
            var entries = allEntries
            entries[dayKey] = Entry(feeling: feeling.rawValue, score: score)
            store(entries, entriesKey)
        }

        let id = morningCheckID(forKey: dayKey)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }

    static func morningCheckID(forKey dayKey: String) -> String {
        "promille.notify.morningCheck.\(dayKey)"
    }

    // MARK: Account backup

    /// Restored answers fill in days this device has none for; a local answer
    /// is the newer one and wins.
    static func merge(_ restored: [String: Entry]) {
        guard !restored.isEmpty else { return }
        var added: [String] = []
        lock.withLock {
            var entries = allEntries
            for (day, entry) in restored where entries[day] == nil {
                entries[day] = entry
                added.append(day)
            }
            if !added.isEmpty { store(entries, entriesKey) }
        }
        guard !added.isEmpty else { return }
        // Answered on another device: this one's question for those days goes.
        let ids = added.map(morningCheckID(forKey:))
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    /// Account switch: the answers go, and so does any morning check still
    /// pending or on the lock screen, or the next account would answer (and
    /// back up) the previous one's night.
    static func clear() {
        lock.withLock {
            UserDefaults.standard.removeObject(forKey: entriesKey)
            UserDefaults.standard.removeObject(forKey: nightsKey)
        }
        let center = UNUserNotificationCenter.current()
        let prefix = morningCheckID(forKey: "")
        center.getPendingNotificationRequests { requests in
            center.removePendingNotificationRequests(
                withIdentifiers: requests.map(\.identifier).filter { $0.hasPrefix(prefix) })
        }
        center.getDeliveredNotifications { delivered in
            center.removeDeliveredNotifications(
                withIdentifiers: delivered.map(\.request.identifier).filter { $0.hasPrefix(prefix) })
        }
    }

    // MARK: Personal correction

    /// Score points added to the forecast for this user, and how many answers
    /// it rests on.
    /// `excluding`: a day left out, so that day's own forecast can be compared
    /// with its answer (day detail).
    static func correction(now: Date = Date(), excluding: String? = nil) -> (offset: Double, answers: Int) {
        var samples: [(residual: Double, ageDays: Double)] = []
        for (dayKey, entry) in allEntries where dayKey != excluding {
            guard let score = entry.score, let feeling = entry.morningFeeling,
                  let day = date(forKey: dayKey) else { continue }
            samples.append((feeling.score - score, max(0, now.timeIntervalSince(day) / 86400)))
        }
        return (correction(samples), samples.count)
    }

    /// Recent nights count more (half weight after 90 days); the mean is pulled
    /// towards 0 as if two answers had matched the forecast exactly, so one odd
    /// morning moves little; capped at about one tier either way.
    static func correction(_ samples: [(residual: Double, ageDays: Double)]) -> Double {
        var weighted = 0.0
        var weights = 2.0
        for s in samples {
            let w = pow(0.5, s.ageDays / 90)
            weighted += w * s.residual
            weights += w
        }
        return min(max(weighted / weights, -1.5), 1.5)
    }

    /// Shown as "An dich angepasst" once the correction rests on a few answers
    /// and actually changes something.
    static func isAdapted(_ c: (offset: Double, answers: Int)) -> Bool {
        c.answers >= 3 && abs(c.offset) >= 0.3
    }

    private static func date(forKey dayKey: String) -> Date? {
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
