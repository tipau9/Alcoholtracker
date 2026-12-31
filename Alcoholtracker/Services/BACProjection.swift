import Foundation
import SwiftUI

// MARK: - BACProjectionInput

// One normalized bundle for every BAC projection. Screens can still call
// BACCalculator directly for isolated one-off math, but app/session projections
// should flow through this so Home, Safety, widgets and Drunk Mode agree on the
// same stomach mode, conservative mode and vomit events.
struct BACProjectionInput {
    let drinks: [Drink]
    let profile: UserProfile
    let stomachStatus: StomachStatus
    let conservative: Bool
    let vomitTimes: [Date]
    var mealEvents: [MealEventValue] = []

    var stableKey: String {
        let drinkKey = drinks.map {
            [
                $0.id.uuidString,
                $0.timestamp.timeIntervalSinceReferenceDate.description,
                $0.volume.description,
                $0.abv.description,
                // A stored 0 means "use learned pace". Include the resolved value so
                // a learned-pace update invalidates cached projections for such drinks.
                $0.effectiveDrinkDurationMinutes.description,
                $0.categoryRaw
            ].joined(separator: ":")
        }.joined(separator: "|")
        let vomitKey = vomitTimes
            .map { $0.timeIntervalSinceReferenceDate.description }
            .joined(separator: "|")
        let mealKey = mealEvents.map {
            "\($0.id.uuidString):\($0.timestamp.timeIntervalSinceReferenceDate):\($0.impact.rawValue):\($0.name)"
        }.joined(separator: "|")
        return [
            drinkKey,
            vomitKey,
            mealKey,
            profile.bacProjectionKey,
            stomachStatus.rawValue,
            conservative.description
        ].joined(separator: "#")
    }

    func currentBAC(at date: Date = Date()) -> Double {
        BACCalculator.currentBAC(
            drinks: drinks,
            profile: profile,
            at: date,
            stomachStatus: stomachStatus,
            conservative: conservative,
            vomitTimes: vomitTimes,
            mealEvents: mealEvents
        )
    }

    func hoursUntil(_ targetBAC: Double, from date: Date = Date()) -> Double? {
        BACCalculator.hoursUntilBAC(
            targetBAC,
            drinks: drinks,
            profile: profile,
            from: date,
            stomachStatus: stomachStatus,
            conservative: conservative,
            vomitTimes: vomitTimes,
            mealEvents: mealEvents
        )
    }

    func peakBAC(intervalMinutes: Double = 10) -> Double {
        BACCalculator.peakBAC(
            drinks: drinks,
            profile: profile,
            intervalMinutes: intervalMinutes,
            stomachStatus: stomachStatus,
            conservative: conservative,
            vomitTimes: vomitTimes,
            mealEvents: mealEvents
        )
    }

    func curve(from start: Date = Date(), hours: Double, intervalMinutes: Double) -> [BACCalculator.BACPoint] {
        BACCalculator.bacCurve(
            drinks: drinks,
            profile: profile,
            from: start,
            hours: hours,
            intervalMinutes: intervalMinutes,
            stomachStatus: stomachStatus,
            conservative: conservative,
            vomitTimes: vomitTimes,
            mealEvents: mealEvents
        )
    }
}

// MARK: - Peak rise

// What the drink previews show, so they match History: the session's BAC peak
// with the drink versus without it. A sober single-drink peak (projectedPeak)
// subtracts elimination over the absorption window and read 0 for a 330 ml beer
// or the first sips of a spirit, while History showed a real peak afterwards.
extension BACProjectionInput {

    private func replacingDrinks(_ newDrinks: [Drink]) -> BACProjectionInput {
        BACProjectionInput(
            drinks: newDrinks,
            profile: profile,
            stomachStatus: stomachStatus,
            conservative: conservative,
            vomitTimes: vomitTimes,
            mealEvents: mealEvents
        )
    }

    private func adding(volume: Double, abv: Double, category: DrinkCategory,
                        drinkDurationMinutes: Double, startedAt: Date?, at now: Date) -> BACProjectionInput? {
        guard volume > 0, abv > 0 else { return nil }
        // Unmanaged: never inserted into a ModelContext.
        let preview = Drink(name: "preview", volume: volume, abv: abv, calories: 0,
                            iconName: "", category: category, timestamp: startedAt ?? now)
        preview.drinkDurationMinutes = drinkDurationMinutes
        return replacingDrinks(drinks + [preview])
    }

    // ponytail: 8 h horizon at 5 min steps; a later peak than that is cut off.
    private func futurePeak(from now: Date) -> Double {
        guard !drinks.isEmpty else { return 0 }
        return curve(from: now, hours: 8, intervalMinutes: 5).map(\.bac).max() ?? 0
    }

    /// "+x ‰": how much the drink, logged now (or started at `startedAt`),
    /// raises the peak still ahead.
    func peakRise(volume: Double, abv: Double, category: DrinkCategory,
                  drinkDurationMinutes: Double = 0, startedAt: Date? = nil,
                  at now: Date = Date()) -> Double? {
        guard let with = adding(volume: volume, abv: abv, category: category,
                                drinkDurationMinutes: drinkDurationMinutes,
                                startedAt: startedAt, at: now) else { return nil }
        return max(0, with.futurePeak(from: now) - futurePeak(from: now))
    }

    /// "Peak x ‰": the whole-session peak History will show with the drink in.
    func sessionPeak(addingVolume volume: Double, abv: Double, category: DrinkCategory,
                     drinkDurationMinutes: Double = 0, startedAt: Date? = nil,
                     at now: Date = Date()) -> Double? {
        adding(volume: volume, abv: abv, category: category,
               drinkDurationMinutes: drinkDurationMinutes,
               startedAt: startedAt, at: now)?.peakBAC()
    }

    /// Settings toggle "Peak danach anzeigen": drink previews show the session
    /// peak with the drink instead of how much it adds.
    static let showPeakAfterKey = "bacPreviewPeakAfter"
    // Read per render: Settings is a separate screen, so a sheet never stays
    // open across a flip of the toggle.
    static var showPeakAfter: Bool { UserDefaults.standard.bool(forKey: showPeakAfterKey) }

    /// The number drink lists and add sheets show: sessionPeak or peakRise, per the setting.
    func preview(volume: Double, abv: Double, category: DrinkCategory,
                 drinkDurationMinutes: Double = 0, startedAt: Date? = nil,
                 at now: Date = Date()) -> Double? {
        Self.showPeakAfter
            ? sessionPeak(addingVolume: volume, abv: abv, category: category,
                          drinkDurationMinutes: drinkDurationMinutes, startedAt: startedAt, at: now)
            : peakRise(volume: volume, abv: abv, category: category,
                       drinkDurationMinutes: drinkDurationMinutes, startedAt: startedAt, at: now)
    }

    /// "1,03 ‰" or "+0,03 ‰", matching preview.
    static func previewText(_ value: Double) -> String {
        showPeakAfter ? value.permilleString : value.signedPermilleString
    }

    /// Row title next to the value in the add sheets.
    static var previewLabel: String { showPeakAfter ? "Peak danach" : "Zum Peak" }

    /// Edit sheet, per the "Peak danach anzeigen" setting like the add sheets:
    /// the session peak with the edited drink, or how much it adds.
    func preview(replacing original: Drink, with edited: Drink) -> Double {
        guard Self.showPeakAfter else { return peakRise(replacing: original, with: edited) }
        return replacingDrinks(drinks.filter { $0.id != original.id } + [edited]).peakBAC()
    }

    /// Edit sheet: the peak with the edited drink minus the peak without it.
    func peakRise(replacing original: Drink, with edited: Drink) -> Double {
        let others = drinks.filter { $0.id != original.id }
        let with = replacingDrinks(others + [edited]).peakBAC()
        let without = others.isEmpty ? 0 : replacingDrinks(others).peakBAC()
        return max(0, with - without)
    }
}

// The session the add/edit sheets preview on. HomeView sets it from
// SessionViewModel; History's day detail sets the day's own context.
private struct BACSessionKey: EnvironmentKey {
    static let defaultValue: BACProjectionInput? = nil
}

extension EnvironmentValues {
    var bacSession: BACProjectionInput? {
        get { self[BACSessionKey.self] }
        set { self[BACSessionKey.self] = newValue }
    }
}

// MARK: - DrinkTimingModel

// Separates "how long the user drinks" from "how long alcohol absorption takes".
// The BAC engine absorbs over the longer of the drinking duration and the gastric
// emptying window; it does not add both windows together.
struct DrinkTimingModel {
    let drinkingStartedAt: Date
    let drinkingFinishedAt: Date
    let absorptionWindowMinutes: Double
    let absorptionFinishedAt: Date

    init(drink: Drink, stomachStatus: StomachStatus, conservative: Bool = false) {
        drinkingStartedAt = drink.timestamp
        drinkingFinishedAt = drink.estimatedFinishedAt
        // Conservative projections retain the physical absorption duration; only
        // bioavailability and elimination assumptions become more cautious.
        absorptionWindowMinutes = BACCalculator.absorptionWindowMinutes(
            category: drink.category,
            volumeML: drink.volume,
            drinkDurationMinutes: drink.drinkDurationMinutes,
            gastric: stomachStatus.absorptionMinutes
        )
        absorptionFinishedAt = drink.timestamp.addingTimeInterval(absorptionWindowMinutes * 60)
    }
}

extension UserProfile {
    var bacProjectionKey: String {
        [
            weight.description,
            height.description,
            genderRaw,
            eliminationRate.description,
            toleranceMode.description,
            birthDate.timeIntervalSinceReferenceDate.description,
            // These do not change the BAC curve itself, but they do change session
            // outputs written by recalculate(): driving readiness, status bands,
            // notifications, widgets and the Live Activity.
            isProbationaryDriver.description,
            warningThreshold.description,
            tipsyThreshold.description,
            drunkThreshold.description,
            carefulThreshold.description,
            dangerThreshold.description
        ].joined(separator: "|")
    }
}
