import Foundation

// MARK: - StomachLog
//
// The Home "Magen" chips describe one night, not the person. They are stored per
// logical day (06:00 to 06:00), so tonight's "leer" neither carries over into the
// next night nor rewrites the curves of past nights. Nights without a pick use
// the default from Settings (UserProfile.defaultStomachStatus).
enum StomachLog {

    private static let storageKey = "stomachLog_v1"

    // "YYYY-MM-DD" (same key as WaterLog) -> StomachStatus raw value
    private static var storage: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: storageKey) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }

    /// The stomach for the night `day` (a logical day, as Calendar.logicalDay
    /// returns it): the Home pick for that night, else `fallback`.
    static func status(forDay day: Date, fallback: StomachStatus) -> StomachStatus {
        storage[WaterLog.key(forDay: day)].flatMap(StomachStatus.init(rawValue:)) ?? fallback
    }

    /// Same for the night a drink or event at `timestamp` belongs to.
    static func status(forNightOf timestamp: Date, fallback: StomachStatus) -> StomachStatus {
        status(forDay: Calendar.current.logicalDay(for: timestamp), fallback: fallback)
    }

    static func set(_ status: StomachStatus, forDay day: Date) {
        var s = storage
        s[WaterLog.key(forDay: day)] = status.rawValue
        storage = s
    }

    static var allEntries: [String: String] { storage }

    /// Restores picks from the account backup; a pick made on this device wins.
    static func merge(_ entries: [String: String]) {
        guard !entries.isEmpty else { return }
        storage = storage.merging(entries) { local, _ in local }
    }

    /// Wipes the picks (used with WaterLog.clear when a different account signs in).
    static func clear() {
        UserDefaults.standard.removeObject(forKey: storageKey)
    }
}
