import Foundation
import SwiftData

// MARK: - DrinkCategory

enum DrinkCategory: String, Codable, CaseIterable {
    case beer      = "beer"
    case wine      = "wine"
    case sparkling = "sparkling"
    case spirits   = "spirits"
    case liqueur   = "liqueur"
    case cocktail  = "cocktail"
    case mixed     = "mixed"
    case shot      = "shot"
    case cider     = "cider"
    case fortified = "fortified"
    case water     = "water"
    case softDrink = "softDrink"
    case juice     = "juice"
    case coffeeTea = "coffeeTea"
    case milk      = "milk"
    case other     = "other"

    var localizedName: String {
        switch self {
        case .beer:      return "Bier"
        case .wine:      return "Wein"
        case .sparkling: return "Sekt und Schaumwein"
        case .spirits:   return "Spirituose"
        case .liqueur:   return "Likör"
        case .cocktail:  return "Cocktail"
        case .mixed:     return "Mischgetränk"
        case .shot:      return "Shot"
        case .cider:     return "Cider"
        case .fortified: return "Likörwein"
        case .water:     return "Wasser"
        case .softDrink: return "Softdrink"
        case .juice:     return "Saft"
        case .coffeeTea: return "Kaffee und Tee"
        case .milk:      return "Milch"
        case .other:     return "Sonstiges"
        }
    }

    var symbolName: String {
        switch self {
        case .beer:      return "mug.fill"
        case .cider:     return "mug.fill"
        case .wine:      return "wineglass.fill"
        case .sparkling: return "sparkles"
        case .fortified: return "wineglass.fill"
        case .spirits:   return "flame.fill"
        case .liqueur:   return "wineglass.fill"
        case .shot:      return "flame.fill"
        case .cocktail:  return "wineglass.fill"
        case .mixed:     return "cylinder.fill"
        case .water:     return "waterbottle.fill"
        case .softDrink: return "cylinder.fill"
        case .juice:     return "takeoutbag.and.cup.and.straw.fill"
        case .coffeeTea: return "cup.and.saucer.fill"
        case .milk:      return "drop.fill"
        case .other:     return "cup.and.saucer"
        }
    }

    // Standard bottle sizes shown in the bottle-mode slider UI.
    var commonBottleSizes: [(label: String, volumeML: Double)] {
        switch self {
        case .spirits, .liqueur:
            return [("0,2 L", 200), ("0,5 L", 500),
                    ("0,7 L", 700), ("1,0 L", 1000)]
        case .beer, .cider:
            return [("0,25 L", 250), ("0,33 L", 330),
                    ("0,5 L", 500), ("0,7 L", 700)]
        case .wine, .sparkling, .fortified:
            return [("0,375 L", 375), ("0,7 L", 700),
                    ("0,75 L", 750), ("1,5 L", 1500)]
        case .water, .softDrink, .juice, .coffeeTea, .milk, .cocktail, .mixed, .shot, .other:
            return [("0,33 L", 330), ("0,5 L", 500),
                    ("0,7 L", 700), ("0,75 L", 750),
                    ("1,0 L", 1000), ("1,5 L", 1500)]
        }
    }

    /// Whether a template's volume is a real bottle or can of this kind
    /// (Corona 0,355 l) rather than a glass (a 0,2 l Kölsch) or a shot.
    func isPackageSize(_ ml: Double) -> Bool {
        switch self {
        // A 0,3 l Alt and a 0,2 l wine are glasses, not packages (0,25 l beer is
        // one of the usual bottles anyway).
        case .beer, .cider:                 return (330...1000).contains(ml)
        case .wine:                         return (375...1500).contains(ml)
        case .sparkling, .fortified:        return (187...1500).contains(ml)
        case .spirits, .liqueur:            return (200...1750).contains(ml)
        default:                            return (200...2000).contains(ml)
        }
    }

    /// Bottle mode's sizes: the usual ones plus the drink's own package and the
    /// ones it is known to be sold in (`extra`, the template's packages).
    /// A 20 ml Underberg is a portion, not a bottle to pour from: sizes under
    /// 100 ml never become one (bottle mode would log a fraction of the drink).
    func bottleSizes(nominal: Double, extra: [Double] = []) -> [(label: String, volumeML: Double)] {
        var sizes = commonBottleSizes
        for ml in (isPackageSize(nominal) ? [nominal] : []) + extra
        where ml >= 100 && !sizes.contains(where: { abs($0.volumeML - ml) < 1 }) {
            sizes.append((Self.litreLabel(ml), ml))
        }
        return sizes.sorted { $0.volumeML < $1.volumeML }
    }

    /// "0,355 L", "0,5 L".
    static func litreLabel(_ ml: Double) -> String {
        (ml / 1000).formatted(.number.precision(.fractionLength(1...3)).locale(Locale(identifier: "de_DE"))) + " L"
    }

    /// Where bottle mode starts: the drink's own package (a 0,33 l beer, a
    /// 0,355 l Corona), else the package it is mostly sold in (Monkey 47:
    /// 0,5 l), else the usual bottle of the category.
    func defaultBottleSize(nominal: Double, extra: [Double] = []) -> Double {
        let sizes = bottleSizes(nominal: nominal, extra: extra).map(\.volumeML)
        if let own = sizes.first(where: { abs($0 - nominal) < 1 }) { return own }
        if let known = extra.first(where: { $0 >= 100 }) { return known }
        switch self {
        case .spirits, .liqueur:            return 700
        case .wine, .sparkling, .fortified: return 750
        default:                            return 500
        }
    }

    // Scales stomachStatus.absorptionMinutes. CO2 accelerates gastric emptying;
    // shots reach peak faster due to small volume and rapid transit.
    var absorptionModifier: Double {
        switch self {
        case .shot:                         return 0.75
        case .beer, .cider, .sparkling:     return 0.85
        case .water, .softDrink, .juice, .coffeeTea, .milk, .cocktail, .mixed, .spirits, .liqueur, .wine, .fortified, .other:
            return 1.0
        }
    }
}

// MARK: - BACStatus

enum BACStatus: Equatable, Hashable, CaseIterable {
    case sober    // < 0.01
    case tipsy    // 0.01 to < 0.3
    case drunk    // 0.3 to < 0.8
    case careful  // 0.8 to < 1.5
    case danger   // >= 1.5

    init(bac: Double) {
        switch bac {
        case ..<0.01:  self = .sober
        case ..<0.3:   self = .tipsy
        case ..<0.8:   self = .drunk
        case ..<1.5:   self = .careful
        default:       self = .danger
        }
    }

    // Uses custom per-user thresholds when available.
    init(bac: Double, profile: UserProfile?) {
        guard let p = profile else {
            self.init(bac: bac)
            return
        }
        switch bac {
        case ..<p.validatedTipsyThreshold:   self = .sober
        case ..<p.validatedDrunkThreshold:   self = .tipsy
        case ..<p.validatedCarefulThreshold: self = .drunk
        case ..<p.validatedDangerThreshold:  self = .careful
        default:                             self = .danger
        }
    }

    var localizedName: String {
        switch self {
        case .sober:   return "Nüchtern"
        case .tipsy:   return "Leicht beschwipst"
        case .drunk:   return "Beschwipst"
        // 0,8 bis 1,5 ‰ liegt bereits klar über dem 0,5-Grenzwert; "Aufpassen"
        // verharmloste das. Ab 1,5 ‰ dann die deutliche Warnung.
        case .careful: return "Fahruntüchtig"
        case .danger:  return "Gefährlich"
        }
    }

    func label(for skin: StatusSkin) -> String { skin.label(for: self) }

    // Used for sorting: higher = more critical
    var level: Int {
        switch self {
        case .sober:   return 0
        case .tipsy:   return 1
        case .drunk:   return 2
        case .careful: return 3
        case .danger:  return 4
        }
    }
}

// MARK: - StomachStatus

enum StomachStatus: String, Codable, CaseIterable {
    case empty = "empty"
    case light = "light"
    case full  = "full"

    var localizedName: String {
        switch self {
        case .empty: return "Leer"
        case .light: return "Leicht gefüllt"
        case .full:  return "Satt"
        }
    }

    var symbolName: String {
        switch self {
        case .empty: return "circle"
        case .light: return "circle.lefthalf.filled"
        case .full:  return "circle.fill"
        }
    }

    var absorptionMinutes: Double {
        switch self {
        case .empty: return 45.0   // fasted: 30-60 min to peak (Widmark)
        case .light: return 75.0   // mixed meal: 60-90 min to peak
        case .full:  return 90.0   // full meal: ~90 min to peak (see note on peakFactor)
        }
    }

    // Peak-BAC scaling = (forensic resorption deficit) × (food/absorption-completeness).
    // A ~10% first-pass loss in the gut wall and liver applies to the whole dose even
    // when fasted, so the empty-stomach factor is 0.90 (forensic minimum) rather than
    // 1.00. Food lowers the peak further on top of that, keeping the empty > light >
    // full gradient.
    //
    // NOTE: the `full` values were softened (peakFactor 0.68 -> 0.75, absorptionMinutes
    // 120 -> 90). The two food hebel (a lower peakFactor AND a longer absorption window
    // that subtracts more elimination) compounded so hard that a single beer's projected
    // peak collapsed to ~0.00 on a full stomach, which is wrong: a full meal cuts the
    // peak by ~30-50%, not ~100%. The net peaks stay monotonic (empty > light > full).
    var peakFactor: Double {
        switch self {
        case .empty: return 0.90
        case .light: return 0.81
        case .full:  return 0.75
        }
    }
}

// MARK: - DrinkTemplate

@Model
final class DrinkTemplate {
    // PERFORMANCE: indexed; name and category indexed via #Index for search and filtering
    @Attribute(.unique) var id: UUID
    #Index<DrinkTemplate>([\.name], [\.categoryRaw])
    var name: String
    var categoryRaw: String
    var volume: Double       // ml
    var abv: Double          // ABV %
    var calories: Int
    var iconName: String     // SF Symbol
    var isCustom: Bool
    var usageCount: Int
    var barcode: String = "" // EAN/UPC barcode; empty = no barcode
    // Folded name the search compares against (set in init; rows from before
    // it existed are filled in by DrinkDatabase's seeding).
    var searchKey: String = ""
    // Packages the drink is sold in, "Dose:440|Flasche:330"; from the catalog.
    var packagesRaw: String = ""

    var category: DrinkCategory {
        get { DrinkCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    init(
        name: String,
        category: DrinkCategory,
        volume: Double,
        abv: Double,
        calories: Int,
        iconName: String? = nil,
        isCustom: Bool = false
    ) {
        self.id = UUID()
        self.name = name
        self.categoryRaw = category.rawValue
        self.volume = volume
        self.abv = abv
        self.calories = calories
        self.iconName = iconName ?? category.symbolName
        self.isCustom = isCustom
        self.usageCount = 0
        self.searchKey = Self.searchKey(name)
    }
}

// MARK: - Search key and packages

extension DrinkTemplate {
    /// Case, accents and ß/ss do not matter: "weissbier" finds "Weißbier".
    static func searchKey(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: germanLocale)
            .replacingOccurrences(of: "ß", with: "ss")
    }

    /// The stored key, or the name folded on the spot for a row seeding has
    /// not reached yet.
    var matchKey: String { searchKey.isEmpty ? Self.searchKey(name) : searchKey }

    static func packagesRaw(_ packages: [(label: String, ml: Double)]) -> String {
        packages.map { "\($0.label):\($0.ml)" }.joined(separator: "|")
    }

    /// Parsed `packagesRaw`; a part without a label or a number is skipped.
    var packages: [(label: String, ml: Double)] {
        packagesRaw.split(separator: "|").compactMap { part in
            let fields = part.split(separator: ":", omittingEmptySubsequences: false)
            guard fields.count == 2, !fields[0].isEmpty, let ml = Double(fields[1]) else { return nil }
            return (String(fields[0]), ml)
        }
    }

    var packageVolumes: [Double] { packages.map(\.ml) }
}

// MARK: - Favourites

extension DrinkTemplate {
    /// The templates logged most often in `drinks` (the caller's window, 30 days),
    /// most first. One rule for Home's "Schnell hinzufügen" and the add sheet's
    /// Favoriten, so both show the same drinks.
    static func favourites(from templates: [DrinkTemplate], drinks: [Drink], limit: Int) -> [DrinkTemplate] {
        var counts: [UUID: Int] = [:]
        for d in drinks {
            guard let tid = d.templateID else { continue }
            counts[tid, default: 0] += 1
        }
        let sorted = templates
            .filter { counts[$0.id] != nil }
            .sorted { (counts[$0.id] ?? 0) > (counts[$1.id] ?? 0) }
        return Array(sorted.prefix(limit))
    }
}
