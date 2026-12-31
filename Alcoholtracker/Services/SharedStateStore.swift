import AppIntents
import Foundation
import WidgetKit

// MARK: - Shared data structures (used by main app, widget extension, Watch app, AppIntents)
// TARGET MEMBERSHIP: Alcoholtracker, PromilleWidgetExtension, PromilleWatch

nonisolated struct SharedDrink: Codable {
    let id: UUID
    let name: String
    let volume: Double
    let abv: Double
    let timestamp: Date
    let iconName: String
    let categoryRaw: String
    let calories: Int

    init(id: UUID, name: String, volume: Double, abv: Double, timestamp: Date, iconName: String, categoryRaw: String = "other", calories: Int = 0) {
        self.id = id; self.name = name; self.volume = volume; self.abv = abv
        self.timestamp = timestamp; self.iconName = iconName
        self.categoryRaw = categoryRaw; self.calories = calories
    }

    // Backward-compatible: missing fields default so old stored JSON still decodes.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id        = try  c.decode(UUID.self,   forKey: .id)
        name      = try  c.decode(String.self, forKey: .name)
        volume    = try  c.decode(Double.self, forKey: .volume)
        abv       = try  c.decode(Double.self, forKey: .abv)
        timestamp = try  c.decode(Date.self,   forKey: .timestamp)
        iconName  = try  c.decode(String.self, forKey: .iconName)
        categoryRaw = (try? c.decode(String.self, forKey: .categoryRaw)) ?? "other"
        calories    = (try? c.decode(Int.self,    forKey: .calories))    ?? 0
    }
}

nonisolated struct SharedDrinkTemplate: Codable, Identifiable {
    let id: UUID
    let name: String
    let volume: Double
    let abv: Double
    let icon: String
}

nonisolated struct SharedSessionData: Codable {
    let currentBAC: Double
    let eliminationRate: Double
    let lastUpdated: Date
    let drinks: [SharedDrink]
    let favoriteDrinks: [SharedDrinkTemplate]
    let statusLabel: String

    static let empty = SharedSessionData(
        currentBAC: 0,
        eliminationRate: 0.15,
        lastUpdated: Date(),
        drinks: [],
        favoriteDrinks: [],
        statusLabel: "Nüchtern"
    )
}

// MARK: - Shared BAC curve (real absorption + elimination, written by the app)

nonisolated struct SharedBACPoint: Codable {
    let date: Date
    let bac: Double
}

// User-facing status config so the widget matches in-app thresholds and skin labels.
nonisolated struct SharedStatusConfig: Codable {
    let tipsyThreshold: Double
    let drunkThreshold: Double
    let carefulThreshold: Double
    let dangerThreshold: Double
    let labels: [String]   // [sober, tipsy, drunk, careful, danger]

    static let fallback = SharedStatusConfig(
        tipsyThreshold: 0.01,
        drunkThreshold: 0.30,
        carefulThreshold: 0.80,
        dangerThreshold: 1.50,
        labels: ["Nüchtern", "Leicht beschwipst", "Beschwipst", "Fahruntüchtig", "Gefährlich"]
    )

    func label(forBAC bac: Double) -> String {
        switch bac {
        case ..<tipsyThreshold:   return labels.count > 0 ? labels[0] : "Nüchtern"
        case ..<drunkThreshold:   return labels.count > 1 ? labels[1] : "Leicht"
        case ..<carefulThreshold: return labels.count > 2 ? labels[2] : "Beschwipst"
        case ..<dangerThreshold:  return labels.count > 3 ? labels[3] : "Fahruntüchtig"
        default:                  return labels.count > 4 ? labels[4] : "Gefährlich"
        }
    }
}

// MARK: - Pending widget drinks (drinks added from Lock Screen Widget or Watch)

nonisolated struct PendingWidgetDrink: Codable {
    let id: UUID
    let name: String
    let volume: Double
    let abv: Double
    let calories: Int
    let iconName: String
    let categoryRaw: String
    let timestamp: Date
}

// MARK: - Store

// nonisolated: widget timeline providers and Lock Screen intents call this
// outside the main actor; everything here is UserDefaults + Codable, both
// thread-safe.
nonisolated enum SharedStateStore {
    private static let sessionKey      = "sharedSession_v1"
    private static let pendingKey      = "pendingWidgetDrinks"
    private static let curveKey        = "bacCurve_v1"
    private static let statusConfigKey = "statusConfig_v1"
    private static let appGroupID      = "group.com.tipau.Alcoholtracker"
    nonisolated(unsafe) private static let defaults: UserDefaults = {
        guard let ud = UserDefaults(suiteName: "group.com.tipau.Alcoholtracker") else {
            assertionFailure("App Group UserDefaults nicht verfügbar — Entitlements prüfen")
            return .standard
        }
        return ud
    }()

    // MARK: Session

    static func readSession() -> SharedSessionData {
        guard let data = defaults.data(forKey: sessionKey),
              let session = try? JSONDecoder().decode(SharedSessionData.self, from: data)
        else {
            return SharedSessionData(
                currentBAC: defaults.double(forKey: "currentBAC"),
                eliminationRate: max(0.05, defaults.double(forKey: "eliminationRate")),
                lastUpdated: (defaults.object(forKey: "bacLastUpdated") as? Date) ?? Date(),
                drinks: [],
                favoriteDrinks: [],
                statusLabel: "Nüchtern"
            )
        }
        return session
    }

    static func writeSession(_ session: SharedSessionData) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        defaults.set(data, forKey: sessionKey)
    }

    /// Account switch: drops every per-user value in the App Group (session
    /// snapshot, curve, pending entries, thresholds, legacy scalar keys), so the
    /// widget, Lock Screen and Siri show nothing of the previous account.
    static func clearAll() {
        for key in [sessionKey, pendingKey, curveKey, statusConfigKey, pendingWaterKey,
                    // Same names as UserDefaults.key* in PersistenceController.swift
                    // (not in the widget target): a key added there goes here too.
                    "currentBAC", "bacStatus", "bacLastUpdated", "eliminationRate",
                    "warningThreshold", "perDrinkBAC", "drivingLimit"] {
            defaults.removeObject(forKey: key)
        }
    }

    // MARK: BAC curve (written by app, read by widget timeline)

    static func writeBACCurve(_ points: [SharedBACPoint]) {
        guard let data = try? JSONEncoder().encode(points) else { return }
        defaults.set(data, forKey: curveKey)
    }

    static func readBACCurve() -> [SharedBACPoint] {
        guard let data = defaults.data(forKey: curveKey),
              let points = try? JSONDecoder().decode([SharedBACPoint].self, from: data)
        else { return [] }
        return points
    }

    /// BAC at `date` from the curve the app last wrote, linear elimination past
    /// its end. nil until the app has written a curve. Used by the widget and by
    /// the Live Activity when the app is not running to push a fresh number.
    static func curveBAC(at date: Date, eliminationRate rate: Double) -> Double? {
        let curve = readBACCurve()
        guard let first = curve.first, let last = curve.last else { return nil }
        if date <= first.date { return max(0, first.bac) }
        if date >= last.date {
            return max(0, last.bac - rate * date.timeIntervalSince(last.date) / 3600.0)
        }
        for i in 1..<curve.count where curve[i].date >= date {
            let a = curve[i - 1], b = curve[i]
            let span = b.date.timeIntervalSince(a.date)
            guard span > 0 else { return max(0, b.bac) }
            let t = date.timeIntervalSince(a.date) / span
            return max(0, a.bac + (b.bac - a.bac) * t)
        }
        return max(0, last.bac)
    }

    // MARK: Status config (thresholds + skin labels)

    static func writeStatusConfig(_ config: SharedStatusConfig) {
        guard let data = try? JSONEncoder().encode(config) else { return }
        defaults.set(data, forKey: statusConfigKey)
    }

    static func readStatusConfig() -> SharedStatusConfig {
        guard let data = defaults.data(forKey: statusConfigKey),
              let config = try? JSONDecoder().decode(SharedStatusConfig.self, from: data)
        else { return .fallback }
        return config
    }

    // MARK: Pending drinks (written by widget/Watch, consumed by main app)

    static func readPendingDrinks() -> [PendingWidgetDrink] {
        guard let data = defaults.data(forKey: pendingKey),
              let list = try? JSONDecoder().decode([PendingWidgetDrink].self, from: data)
        else { return [] }
        return list
    }

    static func appendPendingDrink(_ drink: PendingWidgetDrink) {
        var current = readPendingDrinks()
        current.append(drink)
        if let data = try? JSONEncoder().encode(current) {
            defaults.set(data, forKey: pendingKey)
        }
    }

    static func clearPendingDrinks() {
        defaults.removeObject(forKey: pendingKey)
    }

    // MARK: Pending water glasses (added from the Live Activity's lock screen button)
    //
    // WaterLog itself lives in UserDefaults.standard, not the App Group suite, so
    // the widget extension can't call it directly. It queues a count here instead;
    // SessionViewModel drains it into WaterLog the next time the app is active,
    // mirroring the PendingWidgetDrink queue above.

    private static let pendingWaterKey = "pendingWaterGlasses"

    static func addPendingWaterGlass() {
        defaults.set(defaults.integer(forKey: pendingWaterKey) + 1, forKey: pendingWaterKey)
    }

    static func pendingWaterGlasses() -> Int {
        defaults.integer(forKey: pendingWaterKey)
    }

    static func consumePendingWaterGlasses() -> Int {
        let count = defaults.integer(forKey: pendingWaterKey)
        if count > 0 { defaults.removeObject(forKey: pendingWaterKey) }
        return count
    }
}

// MARK: - Repeat last drink (Lock Screen widget, Live Activity, Siri)

extension SharedStateStore {
    /// Queues the most recent drink again, stamped now, for the app to import.
    /// Returns its name, or nil when there is no drink to repeat yet.
    // nonisolated like the enum: the widget's intents call it off the main actor.
    @discardableResult
    nonisolated static func repeatLastDrink() -> String? {
        guard let last = readSession().drinks.last else { return nil }
        appendPendingDrink(PendingWidgetDrink(
            id: UUID(), name: last.name, volume: last.volume, abv: last.abv,
            calories: last.calories, iconName: last.iconName,
            categoryRaw: last.categoryRaw, timestamp: Date()))
        WidgetCenter.shared.reloadAllTimelines()
        return last.name
    }
}

// MARK: - Taps on the Lock Screen
//
// The intents below are compiled into both targets. As LiveActivityIntents the
// system runs them in the app's process (launching it in the background if
// needed), where onQueued imports the queued entry and updates the Live
// Activity right away. In the widget extension onQueued is nil and the entry
// waits in the queue for the next time the app is opened, as before.

extension SharedStateStore {
    /// Set by the app (PromilleApp, then HomeView); nil in the widget extension.
    @MainActor static var onQueued: (@MainActor () async -> Void)?

    @MainActor static func notifyQueued() async {
        await onQueued?()
    }
}

/// "Letzten Drink nochmal": Lock Screen widget button, and Siri / Shortcuts /
/// Action button in the app. Lives in this file because it is compiled into
/// both targets, so the app can offer it as an App Shortcut.
struct AddLastDrinkIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Letzten Drink nochmal"
    static var description = IntentDescription("Letzten Drink erneut hinzufügen")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let name = SharedStateStore.repeatLastDrink() else {
            return .result(dialog: "Noch kein Drink zum Wiederholen.")
        }
        await SharedStateStore.notifyQueued()
        return .result(dialog: "\(name) eingetragen.")
    }
}

struct AddWaterGlassIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Wasser hinzufügen"
    static var description = IntentDescription("Ein Glas Wasser vermerken")

    func perform() async throws -> some IntentResult {
        SharedStateStore.addPendingWaterGlass()
        await SharedStateStore.notifyQueued()
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// The Live Activity's drink button repeats your last drink (not everyone drinks
// beer); a 0,5 l beer only when there is none yet.
struct AddQuickBeerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Drink nochmal"
    static var description = IntentDescription("Letzten Drink erneut hinzufügen, sonst ein Bier (0,5 l)")
    // Live Activity button only; Shortcuts offers AddLastDrinkIntent ("Drink nochmal").
    static var isDiscoverable: Bool { false }

    func perform() async throws -> some IntentResult {
        if SharedStateStore.repeatLastDrink() == nil {
            SharedStateStore.appendPendingDrink(PendingWidgetDrink(
                id: UUID(),
                name: "Bier (0,5 l)",
                volume: 500,
                abv: 4.9,
                calories: 215,
                iconName: "mug.fill",
                categoryRaw: "beer",
                timestamp: Date()
            ))
        }
        await SharedStateStore.notifyQueued()
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
