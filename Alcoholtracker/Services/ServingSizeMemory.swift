import Foundation

// MARK: - ServingSizeMemory
//
// Remembers the serving size (volume in ml) the user last chose for a given drink
// template, so the next time they open the amount sheet that size ("Dose", "Flasche
// 0,5 L", ...) is pre-selected automatically instead of always defaulting to the
// template's nominal volume. Keyed by templateID, stored in UserDefaults (no
// SwiftData migration needed). A preset is matched back by its volume, so saving the
// chosen volume is enough to restore the chosen format.
enum ServingSizeMemory {

    private static let storageKey = "servingSizeMemory_v1"

    private static var storage: [String: Double] {
        get { UserDefaults.standard.dictionary(forKey: storageKey) as? [String: Double] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }

    /// The user's last chosen volume (ml) for this template, or nil if never set.
    static func volume(for templateID: UUID) -> Double? {
        storage[templateID.uuidString]
    }

    // Preset name next to the volume: Pint and Flasche are both 500 ml, the
    // volume alone cannot tell which one was tapped.
    private static let presetKey = "servingSizePresetMemory_v1"

    private static var presetStorage: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: presetKey) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: presetKey) }
    }

    /// Name of the preset chosen last time, nil for a custom amount.
    static func presetName(for templateID: UUID) -> String? {
        presetStorage[templateID.uuidString]
    }

    /// Persists the chosen volume (and preset, if one was tapped) so it becomes
    /// the default next time.
    static func save(volume: Double, presetName: String? = nil, for templateID: UUID) {
        guard volume > 0 else { return }
        var s = storage
        s[templateID.uuidString] = volume
        storage = s
        var names = presetStorage
        names[templateID.uuidString] = presetName
        presetStorage = names
    }

    /// Account switch: the old account's remembered sizes.
    static func clear() {
        UserDefaults.standard.removeObject(forKey: storageKey)
        UserDefaults.standard.removeObject(forKey: presetKey)
    }

    /// Where the amount sheet starts, what the add list shows and what one tap
    /// on a Home favourite logs: the remembered size, else the template's
    /// nominal volume. A bottle of spirits or wine (e.g. a scanned 0,7 l vodka)
    /// is a package, not a serving: it starts at one glass instead.
    static func startVolume(for template: DrinkTemplate) -> Double {
        if let remembered = volume(for: template.id) { return remembered }
        let serving: Double
        switch template.category {
        case .spirits, .liqueur: serving = 40
        case .wine, .fortified:  serving = 200
        case .sparkling:         serving = 100
        default:                 return template.volume
        }
        return template.volume > 2 * serving ? serving : template.volume
    }
}

// MARK: - BottleMemory
//
// Bottle mode remembers, per drink, how full the bottle was left and how big it
// is, so the next pour starts where the last one ended, also after a relaunch.
enum BottleMemory {

    private static let storageKey = "bottleMemory_v1"

    // templateID -> [level 0...1, bottle size ml]
    private static var storage: [String: [Double]] {
        get { UserDefaults.standard.dictionary(forKey: storageKey) as? [String: [Double]] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }

    static func last(for templateID: UUID) -> (level: Double, size: Double)? {
        guard let v = storage[templateID.uuidString], v.count == 2 else { return nil }
        return (v[0], v[1])
    }

    static func save(level: Double, size: Double, for templateID: UUID) {
        var s = storage
        s[templateID.uuidString] = [level, size]
        storage = s
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: storageKey)
    }

    /// A bottle started a while ago was poured over the time since then, not
    /// in one go at the first glass; 0 (automatic duration) for a fresh one.
    static func pourMinutes(since start: Date, now: Date = Date()) -> Double {
        let minutes = now.timeIntervalSince(start) / 60
        return minutes > 5 ? minutes : 0
    }
}
