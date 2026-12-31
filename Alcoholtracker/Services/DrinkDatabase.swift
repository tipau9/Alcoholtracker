import Foundation
import SwiftData
import CryptoKit
import os

// MARK: - DrinkDatabase
// The built-in catalogue is drink_catalog.json in the app bundle. It is seeded
// into SwiftData whenever the file changed (its hash differs from the last
// seeded one) or the store is empty, so new research lands by editing that one
// file. Seeding is name-based: a name already in the store is never inserted
// twice, and the user's own drinks are never touched.

enum DrinkDatabase {

    private static let seededKey = "catalog.seededHash"
    private static let log = Logger(subsystem: "de.tipau.Promille", category: "catalog")

    struct Package: Decodable {
        let label: String   // "Dose" or "Flasche"
        let ml: Double
    }

    struct CatalogEntry: Decodable {
        let name: String
        let category: String   // DrinkCategory raw value
        let volumeML: Double
        let abv: Double
        let calories: Int
        let iconName: String
        let packages: [Package]?
    }

    struct Catalog: Decodable {
        let version: Int
        let drinks: [CatalogEntry]
    }

    static let catalogURL = Bundle.main.url(forResource: "drink_catalog", withExtension: "json")

    /// Changes with every edit of the file, so a new catalogue seeds without
    /// anyone having to remember a version bump. Reading and hashing it costs a
    /// few milliseconds; decoding happens only when it changed.
    static let catalogHash: String? = catalogURL
        .flatMap { try? Data(contentsOf: $0, options: .alwaysMapped) }
        .map { SHA256.hash(data: $0).map { String(format: "%02x", $0) }.joined() }

    /// nil (and a log line) when the file is missing or unreadable: seeding
    /// then leaves the store as it is and retries on the next launch.
    static func loadCatalog(from url: URL? = catalogURL) -> Catalog? {
        guard let url else {
            log.error("drink_catalog.json missing from the bundle")
            return nil
        }
        do {
            return try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: url))
        } catch {
            log.error("drink_catalog.json unreadable: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    // MARK: Seeding

    /// Previews and the preview store: one synchronous pass.
    static func seedIfNeeded(in context: ModelContext) {
        guard let hash = catalogHash, needsSeed(hash: hash, in: context),
              let catalog = loadCatalog() else { return }
        run(catalog, in: context)
        UserDefaults.standard.set(hash, forKey: seededKey)
    }

    /// The app's launch path: the same pass in slices, yielding between them,
    /// so a first launch with thousands of inserts never freezes the UI.
    static func seed(in context: ModelContext) async {
        guard let hash = catalogHash, needsSeed(hash: hash, in: context),
              let catalog = loadCatalog() else { return }
        var existing = existingByName(in: context)
        var start = 0
        while start < catalog.drinks.count {
            let end = min(start + 500, catalog.drinks.count)
            apply(catalog.drinks[start..<end], existing: &existing, in: context)
            start = end
            await Task.yield()
        }
        finish(in: context)
        UserDefaults.standard.set(hash, forKey: seededKey)
    }

    /// One full pass, no gate, records nothing (the self-check uses it on its
    /// own in-memory store).
    static func run(_ catalog: Catalog, in context: ModelContext) {
        var existing = existingByName(in: context)
        apply(catalog.drinks[...], existing: &existing, in: context)
        finish(in: context)
    }

    // The empty-store case matters for sideloaded builds: the store lives in the
    // App Group container, but the flag lives in standard UserDefaults (keyed by
    // bundle id). When a re-sign or a fresh App Group container leaves an empty
    // store while the flag still reads "seeded", the hash check alone would skip
    // seeding and the drink list would come up empty.
    static func needsSeed(hash: String, in context: ModelContext) -> Bool {
        UserDefaults.standard.string(forKey: seededKey) != hash
            || ((try? context.fetchCount(FetchDescriptor<DrinkTemplate>())) ?? 0) == 0
    }

    /// Clears the seeded flag, so the next launch seeds again (store reset).
    static func forgetSeeding() {
        UserDefaults.standard.removeObject(forKey: seededKey)
    }

    private static func existingByName(in context: ModelContext) -> [String: DrinkTemplate] {
        let rows = (try? context.fetch(FetchDescriptor<DrinkTemplate>())) ?? []
        // A user's own drink can share a catalogue name; the catalogue row wins
        // the slot so it still gets its icon and packages.
        return Dictionary(rows.map { ($0.name, $0) }, uniquingKeysWith: { a, b in a.isCustom ? b : a })
    }

    private static func apply(_ entries: ArraySlice<CatalogEntry>, existing: inout [String: DrinkTemplate],
                              in context: ModelContext) {
        for entry in entries {
            let packages = DrinkTemplate.packagesRaw((entry.packages ?? []).map { ($0.label, $0.ml) })
            guard let row = existing[entry.name] else {
                let template = DrinkTemplate(
                    name: entry.name,
                    category: DrinkCategory(rawValue: entry.category) ?? .other,
                    volume: entry.volumeML,
                    abv: entry.abv,
                    calories: entry.calories,
                    iconName: entry.iconName
                )
                template.packagesRaw = packages
                context.insert(template)
                existing[entry.name] = template
                continue
            }
            guard !row.isCustom else { continue }
            if row.iconName != entry.iconName { row.iconName = entry.iconName }
            if row.packagesRaw != packages { row.packagesRaw = packages }
            if let old = corrected[entry.name], row.volume == old.volume, row.abv == old.abv {
                row.volume = entry.volumeML
                row.abv = entry.abv
                row.calories = entry.calories
            }
        }
    }

    /// Rows from before the stored search key existed get theirs (custom
    /// drinks too), then everything is saved once.
    private static func finish(in context: ModelContext) {
        let unkeyed = (try? context.fetch(FetchDescriptor<DrinkTemplate>(
            predicate: #Predicate { $0.searchKey == "" }))) ?? []
        for row in unkeyed { row.searchKey = DrinkTemplate.searchKey(row.name) }
        context.saveLogged()
    }

    // Values corrected in v7 (the 0,25 l Smirnoff Ice can has 10 %, not the
    // 4 % of the 0,275 l bottle; Veltins V+ has 5 %; Gordon's and Malibu
    // Pineapple come in 0,25 l, Guinness in 0,44 l cans): the old values, fixed
    // to the file's only where an entry still has them, so a change of the
    // user's own stays.
    private static let corrected: [String: (volume: Double, abv: Double)] = [
        "Smirnoff Ice Original": (250, 4.0),
        "Smirnoff Ice Tropical": (250, 4.0),
        "Gordon's Gin & Tonic":  (330, 10.0),
        "Guinness Draught":      (500, 4.2),
        "Malibu Pineapple Dose": (330, 10.0),
        "V+ Cola":               (330, 10.0),
        "Veltins V+ Lemon":      (330, 2.5),
        "Veltins V+ Curuba":     (330, 2.5),
        "Veltins V+ Cola":       (330, 2.0),
        "Veltins V+ Energy":     (330, 2.5),
        "Veltins V+ Apple":      (330, 2.0),
        "Veltins V+ Berry-X":    (330, 2.5),
        "Veltins V+ Grapefruit": (330, 2.0),
        "Veltins V+ Sprizz":     (330, 2.0),
    ]
}
