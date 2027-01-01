import Foundation
import SwiftData
import UIKit

// MARK: - RuntimeSelfCheck
//
// Executes the app's real calculation code at runtime and prints PASS/FAIL lines,
// so the BAC/hydration/hangover math can be verified on a booted simulator in CI
// (not just hand-traced). Completely inert unless the process is launched with the
// `-selfCheck` argument, so it has zero effect on the shipping app.
//
// Run locally / in CI:
//   xcrun simctl launch --console-pty booted com.tipau.Alcoholtracker -selfCheck
// then grep the output for "SELFCHECK".
enum RuntimeSelfCheck {

    static var isRequested: Bool {
        ProcessInfo.processInfo.arguments.contains("-selfCheck")
    }

    /// Stores of checks that leave work behind. A view model finishes its curve
    /// in a task that runs at the next await, after its check is over, and reading
    /// a drink whose container is gone ends the app. The app's own container is
    /// never released either.
    @MainActor static var keptStores: [ModelContainer] = []

    @MainActor
    static func runIfRequested() async {
        guard isRequested else { return }
        var pass = 0, fail = 0

        func check(_ name: String, _ value: Double, _ lo: Double, _ hi: Double) {
            let ok = value >= lo && value <= hi
            if ok { pass += 1 } else { fail += 1 }
            print(String(format: "SELFCHECK %@ %-26@ got=%.4f expected=[%.4f..%.4f]",
                         ok ? "PASS" : "FAIL", name as NSString, value, lo, hi))
        }

        func checkInt(_ name: String, _ value: Int, _ expected: Int) {
            let ok = value == expected
            if ok { pass += 1 } else { fail += 1 }
            print("SELFCHECK \(ok ? "PASS" : "FAIL") \(name) got=\(value) expected=\(expected)")
        }

        // Example body: 75 kg / 180 cm / 25 yo male.
        let profile = UserProfile(weight: 75, height: 180, age: 25, gender: .male)

        // 1) Distribution factor: blood-r after the /0.806 correction (~0.738),
        //    NOT the old body-water 0.595.
        check("distributionFactor", profile.distributionFactor, 0.72, 0.75)

        // 2) Raw Widmark peak for one 0.5 L / 5% beer (~19.7 g alcohol).
        let raw = BACCalculator.bacContribution(
            volume: 500, abv: 5, weight: 75, distributionFactor: profile.distributionFactor)
        check("rawBeerPermille", raw, 0.34, 0.37)

        // 3) Realistic projected peak (light stomach) shown when adding the drink.
        let peak = BACCalculator.projectedPeak(
            volume: 500, abv: 5, category: .beer, profile: profile, stomachStatus: .light)
        check("projectedPeakBeer", peak, 0.08, 0.18)

        // 4) Whole-session peak via the forward integration, sampled.
        let beer = Drink.from(template: DrinkTemplate(
            name: "Test-Bier", category: .beer, volume: 500, abv: 5, calories: 215))
        let sessionPeak = BACCalculator.peakBAC(
            drinks: [beer], profile: profile, stomachStatus: .light)
        check("sessionPeakBeer", sessionPeak, 0.08, 0.20)

        check("durationShotDefault", DrinkDurationEstimator.baseEstimate(category: .shot, volumeML: 40), 1, 1)
        check("durationBeerDefault", DrinkDurationEstimator.baseEstimate(category: .beer, volumeML: 500), 19.5, 20.0)
        check("durationBeerLargeVolume", DrinkDurationEstimator.baseEstimate(category: .beer, volumeML: 1000), 39.5, 40.5)
        check("durationSpiritsScales", DrinkDurationEstimator.baseEstimate(category: .spirits, volumeML: 1000), 39.5, 40.5)
        check("durationWineDefault",
              DrinkDurationEstimator.baseEstimate(category: .wine, volumeML: 200), 9.5, 10.5)
        #if DEBUG
        DrinkPaceMemory.resetForTesting(category: .cider)
        let ciderBase = DrinkDurationEstimator.baseEstimate(category: .cider, volumeML: 500)
        let paceDrink = Drink.from(template: DrinkTemplate(
            name: "Pace-Cider", category: .cider, volume: 500, abv: 5, calories: 215))
        let paceKeyBefore = BACProjectionInput(
            drinks: [paceDrink], profile: profile, stomachStatus: .light,
            conservative: false, vomitTimes: []
        ).stableKey
        DrinkPaceMemory.recordEarlyFinish(category: .cider, baseEstimate: ciderBase, actualMinutes: 10)
        DrinkPaceMemory.recordEarlyFinish(category: .cider, baseEstimate: ciderBase, actualMinutes: 10)
        DrinkPaceMemory.recordEarlyFinish(category: .cider, baseEstimate: ciderBase, actualMinutes: 10)
        let learnedCider = DrinkDurationEstimator.estimate(category: .cider, volumeML: 500)
        check("durationLearnsEarlyFinish", learnedCider, 9.5, 19.0)
        let paceKeyAfter = BACProjectionInput(
            drinks: [paceDrink], profile: profile, stomachStatus: .light,
            conservative: false, vomitTimes: []
        ).stableKey
        checkInt("projectionKeyTracksLearnedPace", paceKeyBefore == paceKeyAfter ? 0 : 1, 1)
        DrinkPaceMemory.resetForTesting(category: .cider)
        #endif

        let projection = BACProjectionInput(
            drinks: [beer],
            profile: profile,
            stomachStatus: .light,
            conservative: false,
            vomitTimes: []
        )
        let projectionSampleTime = beer.timestamp.addingTimeInterval(64 * 60)
        let projectedAtPeak = projection.currentBAC(at: projectionSampleTime)
        let directAtPeak = BACCalculator.currentBAC(
            drinks: [beer], profile: profile, at: projectionSampleTime, stomachStatus: .light)
        checkInt("projectionMatchesCalculator", abs(projectedAtPeak - directAtPeak) < 0.0001 ? 1 : 0, 1)

        check("barcodeABVClampHigh", BarcodeService.sanitizedABV(240), 80, 80)
        check("barcodeABVClampLow", BarcodeService.sanitizedABV(-4), 0, 0)
        check("barcodeVolumeClampLow", BarcodeService.sanitizedVolumeML(0), 5, 5)
        check("barcodeVolumeClampHigh", BarcodeService.sanitizedVolumeML(5000), 3000, 3000)
        checkInt("barcodeAlcoholicWaterFallback",
                 BarcodeService.sanitizedCategory(.water, abv: 5) == .mixed ? 1 : 0, 1)
        check("barcodePackSingleBottleML", BarcodeService.parseVolumeML(from: "6 x 330 ml") ?? 0, 330, 330)
        check("barcodePackSingleBottleL", BarcodeService.parseVolumeML(from: "4x0.5l") ?? 0, 500, 500)
        let localCandidate = DrinkTemplateCandidate(
            name: "Local Beer", abv: 5, barcode: "123", volume: 500, category: .beer, source: .local
        )
        checkInt("barcodeCandidateSourceLocal", localCandidate.source == .local ? 1 : 0, 1)

        let dynamicWater = HydrationCalculator.dynamicWaterTargetMl(
            for: [beer], profile: profile, extraSweatML: 200, vomitCount: 1
        )
        check("dynamicWaterTargetAddsHeatVomit", Double(dynamicWater), 450, 700)

        // 5) Status banding at a known BAC.
        checkInt("statusAt_0_9", BACStatus(bac: 0.9, profile: profile).level,
                 BACStatus.careful.level)

        // 6) Hydration: one beer is net hydrating (475 ml water in - ~197 ml diuresis).
        check("netHydrationBeer", HydrationCalculator.netHydration(drink: beer), 250, 300)

        // 7) Hangover stays mild for a single light beer.
        let hang = HangoverPredictor.predict(
            drinks: [beer], profile: profile, waterGlasses: 0)
        checkInt("hangoverSingleBeer_isMildOrNone",
                 (hang == .none || hang == .mild) ? 1 : 0, 1)

        let hydratedHigh = HangoverPredictor.predict(
            peakBAC: 1.9,
            durationHours: 5,
            waterGlasses: 6,
            drinksCount: 8
        )
        checkInt("hangover_1_9_notLethal",
                 hydratedHigh == .lethal ? 0 : 1, 1)

        let medicalAlarm = HangoverPredictor.predict(
            peakBAC: 4.1,
            durationHours: 5,
            waterGlasses: 6,
            drinksCount: 8
        )
        checkInt("hangover_4_1_lethal",
                 medicalAlarm == .lethal ? 1 : 0, 1)

        // 7b) Learned hangover correction: one answer is shrunk (1.5 / (2 + 1)),
        //     many are capped at one tier, and it never undercuts the peak floor
        //     or the medical alarm.
        check("hangoverCorrection_oneAnswerShrunk",
              HangoverLog.correction([(residual: 1.5, ageDays: 0)]), 0.49, 0.51)
        check("hangoverCorrection_capped",
              HangoverLog.correction(Array(repeating: (residual: 4.0, ageDays: 0.0), count: 50)), 1.49, 1.51)
        let flooredHigh = HangoverPredictor.predict(
            peakBAC: 2.1, durationHours: 1, waterGlasses: 10, drinksCount: 3, personalOffset: -1.5)
        checkInt("hangoverCorrection_keepsFloor", flooredHigh >= .moderate ? 1 : 0, 1)
        let alarmStays = HangoverPredictor.predict(
            peakBAC: 3.2, durationHours: 1, waterGlasses: 10, drinksCount: 3, personalOffset: -1.5)
        checkInt("hangoverCorrection_alarmStays", alarmStays == .lethal ? 1 : 0, 1)

        // 7c) Home section order: sections added in an update land where they
        //     were drawn before (stomach + event cards on top, even above a
        //     tile block the user moved up), the rest keeps the user's order,
        //     unknown ids are dropped.
        let merged = DetailedHomeView.mergedOrder(
            stored: ["grid", "bacCurve", "gone", "milestone", "hydration", "dayStats", "favStrip", "drinkHistory", "safetyActions"])
        checkInt("homeOrder_newBeforeCurve",
                 Array(merged.prefix(4)) == ["stomachStatus", "sessionEvents", "grid", "bacCurve"] ? 1 : 0, 1)
        checkInt("homeOrder_complete",
                 Set(merged) == Set(DetailedHomeView.defaultSectionOrder) && merged.count == DetailedHomeView.defaultSectionOrder.count ? 1 : 0, 1)
        let eventsProfile = UserProfile(weight: 75, height: 180, age: 25, gender: .male)
        eventsProfile.activeWidgetsRaw = "water,bacCurve"
        checkInt("widgets_eventsDefaultOn", eventsProfile.activeWidgets.contains(.sessionEvents) ? 1 : 0, 1)
        eventsProfile.activeWidgets = [.water]
        checkInt("widgets_eventsOffSticks",
                 !eventsProfile.activeWidgets.contains(.sessionEvents) && eventsProfile.activeWidgetsRaw == "water" ? 1 : 0, 1)

        // 7d) Time-only wheel: the picked clock time lands on the right date.
        //     Add sheet at 00:30: 23:50 is last night (40 min ago), 01:00 snaps
        //     back to now. Edit sheet: a drink logged at 00:10 moved to 23:50 goes
        //     20 min back, not 23 h ahead.
        let wheelCal = Calendar.current
        func march14(_ h: Int, _ m: Int) -> Date {
            wheelCal.date(from: DateComponents(year: 2026, month: 3, day: 14, hour: h, minute: m)) ?? .distantPast
        }
        let wheelNow = march14(0, 30)
        let addLastNight = wheelCal.placing(timeOf: march14(23, 50), near: wheelNow,
                                            back: 23 * 3600, ahead: 3600, now: wheelNow)
        check("wheel_afterMidnightLastNight", addLastNight.timeIntervalSince(wheelNow) / 60, -40.5, -39.5)
        let addSnap = wheelCal.placing(timeOf: march14(1, 0), near: wheelNow,
                                       back: 23 * 3600, ahead: 3600, now: wheelNow)
        check("wheel_overshootSnapsToNow", addSnap.timeIntervalSince(wheelNow), -1, 1)
        let logged = march14(0, 10)
        let editBack = wheelCal.placing(timeOf: march14(23, 50), near: logged,
                                        back: 12 * 3600, ahead: 12 * 3600, now: wheelNow)
        check("wheel_editBeforeMidnight", editBack.timeIntervalSince(logged) / 60, -20.5, -19.5)

        // 7e) Bottle mode starts on the drink's own package, else the usual bottle.
        checkInt("bottle_beerDefault", Int(DrinkCategory.beer.defaultBottleSize(nominal: 200)), 500)
        checkInt("bottle_beerOwnPackage", Int(DrinkCategory.beer.defaultBottleSize(nominal: 330)), 330)
        checkInt("bottle_wineDefault", Int(DrinkCategory.wine.defaultBottleSize(nominal: 150)), 750)
        checkInt("bottle_coronaOwnPackage", Int(DrinkCategory.beer.defaultBottleSize(nominal: 355)), 355)
        checkInt("bottle_wineGlassIsNoBottle", Int(DrinkCategory.wine.defaultBottleSize(nominal: 200)), 750)
        checkInt("bottle_altGlassIsNoBottle", Int(DrinkCategory.beer.defaultBottleSize(nominal: 300)), 500)
        checkInt("bottle_knownPackage", Int(DrinkCategory.spirits.defaultBottleSize(nominal: 40, extra: [500])), 500)
        checkInt("bottle_portionIsNoBottle", Int(DrinkCategory.liqueur.defaultBottleSize(nominal: 20, extra: [20, 500])), 500)

        // 7f) Templates store their search key and packages: search folds case,
        //     accents and ß; a malformed package part is skipped, not guessed.
        checkInt("tpl_searchKeyFolds", DrinkTemplate.searchKey("Weißbier Jäger") == "weissbier jager" ? 1 : 0, 1)
        let pkgTemplate = DrinkTemplate(name: "Kölsch", category: .beer, volume: 440, abv: 4.8, calories: 0)
        checkInt("tpl_initSetsKey", pkgTemplate.searchKey == "kolsch" ? 1 : 0, 1)
        pkgTemplate.packagesRaw = DrinkTemplate.packagesRaw([("Dose", 440), ("Flasche", 330)])
        checkInt("tpl_packagesRoundTrip", pkgTemplate.packageVolumes == [440, 330] ? 1 : 0, 1)
        checkInt("tpl_packagesLabel", pkgTemplate.packages.first?.label == "Dose" ? 1 : 0, 1)
        pkgTemplate.packagesRaw = "Dose:abc|:330|Flasche:500"
        checkInt("tpl_packagesMalformed", pkgTemplate.packageVolumes == [500] ? 1 : 0, 1)
        pkgTemplate.searchKey = ""
        checkInt("tpl_matchKeyFallback", pkgTemplate.matchKey == "kolsch" ? 1 : 0, 1)

        // 8) Sobriety projection. Query from just after the absorption window, when
        //    BAC is near its peak: at the drink timestamp itself BAC is still ~0
        //    (nothing absorbed yet), so a from-timestamp query correctly returns 0.
        let afterPeak = beer.timestamp.addingTimeInterval(64 * 60)
        let hrs = BACCalculator.hoursUntilBAC(
            0.0, drinks: [beer], profile: profile, from: afterPeak, stomachStatus: .light) ?? -1
        check("hoursUntilSober", hrs, 0.3, 6.0)

        // 9) Display formatting (no mistakes in displayed information).
        checkInt("permilleStringFormat", (0.5).permilleString == "0,50 ‰" ? 1 : 0, 1)
        checkInt("signedPermilleFormat", (0.13).signedPermilleString == "+0,13 ‰" ? 1 : 0, 1)

        // 10) Jam roulette wire format: the shared id + winner survive a Codable
        //     round-trip, so every member dedups on the same draw and the wheel
        //     lands on the same person (the "visible for all users" guarantee).
        do {
            let starterID = UUID()
            let payload = JamRoulettePayload(
                jamID: UUID(), participants: ["A", "B", "C"], winnerIndex: 2,
                starterName: "Max", starterID: starterID)
            let data = try JSONEncoder().encode(payload)
            let decoded = try JSONDecoder().decode(JamRoulettePayload.self, from: data)
            let ok = decoded.id == payload.id && decoded.winnerIndex == 2
                && decoded.participants.count == 3 && decoded.jamID == payload.jamID
                && decoded.starterID == starterID
            checkInt("jamRouletteCodecRoundTrip", ok ? 1 : 0, 1)
        } catch {
            checkInt("jamRouletteCodecRoundTrip", 0, 1)
        }

        // 11) History logical day: a night out (02:00) belongs to the previous
        //     evening, so 02:00 today and 22:00 yesterday share one logical day.
        let cal = Calendar.current
        if let at2am = cal.date(bySettingHour: 2, minute: 0, second: 0, of: Date()),
           let at10pm = cal.date(bySettingHour: 22, minute: 0, second: 0, of: Date()),
           let prev10pm = cal.date(byAdding: .day, value: -1, to: at10pm) {
            checkInt("logicalDayNightSpansOneDay",
                     cal.logicalDay(for: at2am) == cal.logicalDay(for: prev10pm) ? 1 : 0, 1)
        }

        // 12) Tolerance mode lifts the elimination floor to 0.20 permille/h.
        let tol = UserProfile(weight: 75, height: 180, age: 25, gender: .male)
        tol.toleranceMode = true
        check("toleranceEliminationFloor", tol.effectiveEliminationRate, 0.20, 0.20)

        // 13) Probezeit / novice driver: not fahrbereit at 0.3, normal driver is.
        let novice = UserProfile(weight: 75, height: 180, age: 19, gender: .male)
        novice.isProbationaryDriver = true
        checkInt("probationaryBlockedAt_0_3", novice.mayDrive(at: 0.3) ? 0 : 1, 1)
        checkInt("normalDriverOkAt_0_3", profile.mayDrive(at: 0.3) ? 1 : 0, 1)

        // 14) HealthKit: the alcohol grams that drive the logged "standard drinks"
        //     value (HealthKitService logs alcoholGrams / 10).
        check("healthKitAlcoholGrams", beer.alcoholGrams, 19.0, 20.0)

        // 15) Live Activity / AppIntents tail model (AlcoholKinetics, mixed-order).
        //     From peak 1.0 at beta 0.15: linear above km, so 1.0 - 0.15*2 = 0.70.
        check("liveActivityBacAtTime",
              AlcoholKinetics.bacAtTime(peakBAC: 1.0, hoursSincePeak: 2, beta: 0.15), 0.68, 0.72)
        //     Hours from 1.0 to 0.5 at 0.15 = ~3.33 h.
        check("liveActivityHoursToThreshold",
              AlcoholKinetics.hoursUntilThreshold(peakBAC: 1.0, threshold: 0.5, beta: 0.15), 3.0, 3.7)

        // 16) Widget data contract: the BAC curve the app writes to the App Group
        //     is read back intact (this is exactly what the widget/Live Activity read).
        let written = [SharedBACPoint(date: Date(), bac: 0.42),
                       SharedBACPoint(date: Date().addingTimeInterval(900), bac: 0.51)]
        SharedStateStore.writeBACCurve(written)
        let readBack = SharedStateStore.readBACCurve()
        let curveOK = readBack.count == 2 && abs((readBack.last?.bac ?? 0) - 0.51) < 0.001
        checkInt("widgetCurveRoundTrip", curveOK ? 1 : 0, 1)

        // 17) Konservativ/Worst-Case mode drops the resorption deficit but retains
        //     physical absorption timing, so the cautious peak remains above the
        //     realistic peak without making the live value jump there instantly.
        let consProfile = UserProfile(weight: 87, height: 196, age: 25, gender: .male)
        let consPeak = BACCalculator.projectedPeak(
            volume: 200, abv: 40, category: .spirits, profile: consProfile,
            stomachStatus: .light, conservative: true)
        let realPeak = BACCalculator.projectedPeak(
            volume: 200, abv: 40, category: .spirits, profile: consProfile,
            stomachStatus: .light, conservative: false)
        check("conservativeRumPeak", consPeak, 0.70, 0.85)
        checkInt("conservativeAboveRealistic", consPeak > realPeak ? 1 : 0, 1)
        //     A worst-case sobriety time must also be >= the realistic one.
        let consDrink = Drink.from(template: DrinkTemplate(
            name: "Rum", category: .spirits, volume: 200, abv: 40, calories: 0))
        let realHrs = BACCalculator.hoursUntilBAC(
            0.5, drinks: [consDrink], profile: consProfile,
            from: consDrink.timestamp, stomachStatus: .light, conservative: false) ?? -1
        let consHrs = BACCalculator.hoursUntilBAC(
            0.5, drinks: [consDrink], profile: consProfile,
            from: consDrink.timestamp, stomachStatus: .light, conservative: true) ?? -1
        checkInt("conservativeSoberTimeLonger", consHrs >= realHrs ? 1 : 0, 1)
        consProfile.toleranceMode = true
        check("conservativeWidgetRateUsesBase", consProfile.resolvedEliminationRate(conservative: true),
              consProfile.eliminationRate, consProfile.eliminationRate)

        // 18) Exact dehydration compensation: three 40 ml vodka shots (40%) leave a
        //     net deficit; the compensation must gross that up for ADH pass-through
        //     (so it exceeds the bare deficit) and the TBW-relative fraction must be
        //     a small single-digit-permille share of body water.
        let vodka = (0..<3).map { _ in
            Drink.from(template: DrinkTemplate(
                name: "Vodka", category: .spirits, volume: 40, abv: 40, calories: 0))
        }
        let vodkaNet   = HydrationCalculator.sessionNetHydration(drinks: vodka)
        let bareDef    = HydrationCalculator.recommendedExtraWaterMl(drinks: vodka)
        let exactComp  = HydrationCalculator.compensationWaterMl(for: vodka)
        check("dehydrationCompensation", Double(exactComp), 360, 420)
        checkInt("compensationAboveBareDeficit", exactComp > bareDef ? 1 : 0, 1)
        check("dehydrationFractionTBW",
              HydrationCalculator.dehydrationFraction(netML: vodkaNet, profile: profile), 0.005, 0.009)

        // 19) Michaelis-Menten tail: below km elimination is first-order, so dropping
        //     to a low threshold takes LONGER than to a higher one relative to a
        //     straight line, and the curve still reaches sober (0) in finite time.
        let mmBeer = Drink.from(template: DrinkTemplate(
            name: "MM-Bier", category: .beer, volume: 500, abv: 5, calories: 215))
        let mmStart = mmBeer.timestamp.addingTimeInterval(64 * 60)   // just past the peak
        let hrsTo010 = BACCalculator.hoursUntilBAC(0.10, drinks: [mmBeer], profile: profile,
                                                   from: mmStart, stomachStatus: .light) ?? -1
        let hrsTo005 = BACCalculator.hoursUntilBAC(0.05, drinks: [mmBeer], profile: profile,
                                                   from: mmStart, stomachStatus: .light) ?? -1
        let hrsToZero = BACCalculator.hoursUntilBAC(0.0, drinks: [mmBeer], profile: profile,
                                                    from: mmStart, stomachStatus: .light) ?? -1
        checkInt("mmTailFirstOrderSlower", hrsTo005 > hrsTo010 ? 1 : 0, 1)
        check("mmTailReachesSober", hrsToZero, 0.3, 8.0)

        // 20) Taktisches Übergeben: vomiting 5 min into a 200 ml rum (still being
        //     absorbed) leaves far less alcohol in the blood 90 min later than with
        //     no vomit, and lowers the whole-session peak.
        let vomitBase  = Date()
        let vomitRum   = Drink.from(template: DrinkTemplate(
            name: "Rum", category: .spirits, volume: 200, abv: 40, calories: 0),
            timestamp: vomitBase)
        let at90        = vomitBase.addingTimeInterval(90 * 60)
        let bacNoVomit  = BACCalculator.currentBAC(drinks: [vomitRum], profile: consProfile,
                                                   at: at90, stomachStatus: .light)
        let bacVomited  = BACCalculator.currentBAC(drinks: [vomitRum], profile: consProfile,
                                                   at: at90, stomachStatus: .light,
                                                   vomitTimes: [vomitBase.addingTimeInterval(5 * 60)])
        checkInt("vomitReducesBAC", bacVomited < bacNoVomit ? 1 : 0, 1)
        let peakNoVomit = BACCalculator.peakBAC(drinks: [vomitRum], profile: consProfile, stomachStatus: .light)
        let peakVomited = BACCalculator.peakBAC(drinks: [vomitRum], profile: consProfile, stomachStatus: .light,
                                                vomitTimes: [vomitBase.addingTimeInterval(5 * 60)])
        checkInt("vomitLowersPeak", peakVomited < peakNoVomit ? 1 : 0, 1)

        // 21) Full-stomach beer must NOT collapse to ~0 (the softened full-stomach
        //     parameters): a 0.5 L / 5% beer on a full stomach should still show a
        //     small but clearly non-zero peak, and stay below the lighter-stomach
        //     values so the empty > light > full gradient holds.
        let fullBeer = BACCalculator.projectedPeak(
            volume: 500, abv: 5, category: .beer, profile: profile, stomachStatus: .full)
        let lightBeer = BACCalculator.projectedPeak(
            volume: 500, abv: 5, category: .beer, profile: profile, stomachStatus: .light)
        let emptyBeer = BACCalculator.projectedPeak(
            volume: 500, abv: 5, category: .beer, profile: profile, stomachStatus: .empty)
        check("fullStomachBeerNonZero", fullBeer, 0.04, 0.13)
        checkInt("stomachPeakGradient", (emptyBeer > lightBeer && lightBeer > fullBeer) ? 1 : 0, 1)

        // 22) "Konservativ in ganzer App" flag wiring: the app-wide switch turns on
        //     both the app-wide and the safety conservative model; the safety-only
        //     switch turns on only the safety side. Also a full session's app-wide
        //     conservative current BAC must exceed the realistic one.
        let appCons = UserProfile(weight: 75, height: 180, age: 25, gender: .male)
        appCons.conservativeEverywhere = true
        checkInt("everywhereImpliesApp", appCons.conservativeForApp ? 1 : 0, 1)
        checkInt("everywhereImpliesSafety", appCons.conservativeForSafety ? 1 : 0, 1)
        let safetyOnly = UserProfile(weight: 75, height: 180, age: 25, gender: .male)
        safetyOnly.conservativeSafety = true
        checkInt("safetyOnlyNotApp", safetyOnly.conservativeForApp ? 0 : 1, 1)
        checkInt("safetyOnlyIsSafety", safetyOnly.conservativeForSafety ? 1 : 0, 1)
        let appConsBeer = BACCalculator.currentBAC(
            drinks: [beer], profile: appCons, at: afterPeak,
            stomachStatus: .light, conservative: appCons.conservativeForApp)
        let realBeerNow = BACCalculator.currentBAC(
            drinks: [beer], profile: appCons, at: afterPeak, stomachStatus: .light)
        checkInt("appConservativeAboveRealistic", appConsBeer > realBeerNow ? 1 : 0, 1)

        // Low legacy weights remain invalid in the UI, but their BAC math must not
        // raise them to the 35 kg form-validation floor and underestimate exposure.
        let lowWeightProfile = UserProfile(weight: 32, height: 150, age: 25, gender: .female)
        check("legacyLowWeightPreservedForSafety", lowWeightProfile.validatedWeight, 32, 32)

        // DIAGNOSTIC: 200 ml rum (40%) for an 87 kg / 196 cm male, the user's case.
        // Prints (does not assert) the real values the engine produces so we can see
        // exactly why the shown peak is what it is and how the assumptions move it.
        let rumProfile = UserProfile(weight: 87, height: 196, age: 25, gender: .male)
        let rumGrams = 200.0 * 0.40 * 0.789
        let rumRaw = BACCalculator.bacContribution(
            volume: 200, abv: 40, weight: 87, distributionFactor: rumProfile.distributionFactor)
        let window = BACCalculator.absorptionWindowMinutes(
            category: .spirits, volumeML: 200, drinkDurationMinutes: 0,
            gastric: StomachStatus.light.absorptionMinutes)
        print(String(format: "DIAG rum r=%.4f grams=%.1f rawPeak=%.4f absorptionWindowMin=%.0f",
                     rumProfile.distributionFactor, rumGrams, rumRaw, window))
        for s in [StomachStatus.empty, .light, .full] {
            let pk = BACCalculator.projectedPeak(
                volume: 200, abv: 40, category: .spirits, profile: rumProfile, stomachStatus: s)
            print(String(format: "DIAG rum projectedPeak[%@]=%.4f", s.rawValue as NSString, pk))
        }
        // Faster drinking (30 min) instead of the 100 min spirits estimate.
        let fast = BACCalculator.projectedPeak(
            volume: 200, abv: 40, category: .spirits, profile: rumProfile,
            stomachStatus: .light, drinkDurationMinutes: 30)
        print(String(format: "DIAG rum projectedPeak[light,30minDrinking]=%.4f", fast))

        // 23) Regression guard: editing a drink's volume must immediately update
        //     currentBAC, not wait for the 30 s timer. Before the force fix, the
        //     loadTodaysDrinks idempotency guard skipped recalculate() because the
        //     session ID set was unchanged after an in-place volume edit.
        if let box = try? ModelContainer(
            for: Schema([Drink.self, DrinkTemplate.self, VomitEvent.self, MealEvent.self, BreathalyzerReading.self]),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        ) {
            keptStores.append(box)
            let ctx = box.mainContext
            let p23 = UserProfile(weight: 75, height: 180, age: 25, gender: .male)
            let vm  = SessionViewModel()
            vm.configure(profile: p23, context: ctx)
            let d23 = Drink.from(
                template: DrinkTemplate(name: "selfcheck-update", category: .beer,
                                        volume: 500, abv: 5, calories: 215),
                timestamp: Date().addingTimeInterval(-75 * 60))
            vm.addDrink(d23)
            let bac1 = vm.currentBAC
            vm.updateDrink(d23, volume: 1000, timestamp: d23.timestamp, durationMinutes: d23.drinkDurationMinutes)
            let bac2 = vm.currentBAC
            checkInt("updateDrinkRecalculates", (bac1 > 0.001 && bac2 > bac1) ? 1 : 0, 1)
        }

        // 24) Curve cache: repeated reads return the identical memoized curve,
        //     and adding a drink invalidates it immediately (a mutation must
        //     never serve a stale curve out of the 60s time bucket).
        if let box24 = try? ModelContainer(
            for: Schema([Drink.self, DrinkTemplate.self, VomitEvent.self, MealEvent.self, BreathalyzerReading.self]),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        ) {
            keptStores.append(box24)
            let ctx24 = box24.mainContext
            let p24 = UserProfile(weight: 75, height: 180, age: 25, gender: .male)
            let vm24 = SessionViewModel()
            vm24.configure(profile: p24, context: ctx24)
            vm24.addDrink(Drink.from(
                template: DrinkTemplate(name: "cache-beer-1", category: .beer,
                                        volume: 500, abv: 5, calories: 215),
                timestamp: Date().addingTimeInterval(-30 * 60)))
            let c1 = vm24.bacCurve
            let c2 = vm24.bacCurve
            let stable = c1.count == c2.count
                && zip(c1, c2).allSatisfy { $0.0.bac == $0.1.bac && $0.0.date == $0.1.date }
            checkInt("curveCacheStableRead", (stable && !c1.isEmpty) ? 1 : 0, 1)
            let peak1 = c1.map(\.bac).max() ?? 0
            vm24.addDrink(Drink.from(
                template: DrinkTemplate(name: "cache-beer-2", category: .beer,
                                        volume: 500, abv: 5, calories: 215),
                timestamp: Date().addingTimeInterval(-20 * 60)))
            let peak2 = vm24.bacCurve.map(\.bac).max() ?? 0
            checkInt("curveCacheInvalidatesOnAdd", (peak1 > 0.001 && peak2 > peak1) ? 1 : 0, 1)
        }

        // 25) History edits mutate an existing SwiftData object in place. A normal
        // reload must compare BAC input values, not only object ids, so Home updates
        // immediately without waiting for the 30 s timer.
        if let box25 = try? ModelContainer(
            for: Schema([Drink.self, DrinkTemplate.self, VomitEvent.self, MealEvent.self, BreathalyzerReading.self]),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        ) {
            keptStores.append(box25)
            let ctx25 = box25.mainContext
            let p25 = UserProfile(weight: 75, height: 180, age: 25, gender: .male)
            let vm25 = SessionViewModel()
            vm25.configure(profile: p25, context: ctx25)
            let d25 = Drink.from(
                template: DrinkTemplate(name: "selfcheck-history-edit", category: .beer,
                                        volume: 500, abv: 5, calories: 215),
                timestamp: Date().addingTimeInterval(-75 * 60))
            vm25.addDrink(d25)
            let bacBeforeEdit = vm25.currentBAC
            d25.volume *= 2
            try? ctx25.save()
            vm25.loadTodaysDrinks()
            checkInt("nonForceReloadDetectsEdit",
                     (bacBeforeEdit > 0.001 && vm25.currentBAC > bacBeforeEdit) ? 1 : 0, 1)
        }

        // 26) Probezeit changes the legal target without changing any drinks. Its
        // value must be part of the reload signature so the App Group, widget and
        // Live Activity immediately switch from 0,5 to the 0,0 target.
        if let box26 = try? ModelContainer(
            for: Schema([Drink.self, DrinkTemplate.self, VomitEvent.self, MealEvent.self, BreathalyzerReading.self]),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        ) {
            keptStores.append(box26)
            let ctx26 = box26.mainContext
            let p26 = UserProfile(weight: 75, height: 180, age: 25, gender: .male)
            let vm26 = SessionViewModel()
            vm26.configure(profile: p26, context: ctx26)
            check("normalDrivingLimitWritten", UserDefaults.widgetShared.double(forKey: UserDefaults.keyDrivingLimit), 0.5, 0.5)
            p26.isProbationaryDriver = true
            vm26.configure(profile: p26, context: ctx26)
            check("probationaryDrivingLimitWritten", UserDefaults.widgetShared.double(forKey: UserDefaults.keyDrivingLimit), 0, 0)
        }

        // 27) Photos are encrypted per account: the owner opens them, another
        // account's key and the unowned (plain) path do not, and the stored file
        // holds no readable JPEG.
        do {
            let a = "selfcheck-photo-a", b = "selfcheck-photo-b"
            if PhotoKeychain.key(for: a, create: true) == nil || PhotoKeychain.key(for: b, create: true) == nil {
                print("SELFCHECK SKIP photoEncryption keychain unavailable in this build")
            } else {
                let img = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { ctx in
                    UIColor.red.setFill()
                    ctx.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
                }
                if let name = PhotoMemoryService.save(img, owner: a) {
                    checkInt("photoEncryptedOnDisk", PhotoMemoryService.isEncryptedOnDisk(name) ? 1 : 0, 1)
                    checkInt("photoOwnerCanOpen", PhotoMemoryService.load(name, owner: a) != nil ? 1 : 0, 1)
                    checkInt("photoOtherAccountCannotOpen", PhotoMemoryService.load(name, owner: b) == nil ? 1 : 0, 1)
                    checkInt("photoUnownedPathCannotOpen", PhotoMemoryService.load(name, owner: nil) == nil ? 1 : 0, 1)
                    PhotoMemoryService.delete(name)
                } else {
                    checkInt("photoEncryptedSave", 0, 1)
                }
            }
            PhotoKeychain.deleteKey(for: a)
            PhotoKeychain.deleteKey(for: b)

            // The account boundary itself: signed out sees only unowned photos,
            // an account sees its own and never another's.
            let pa = PhotoMemory(filename: "a.enc", ownerID: a)
            let pb = PhotoMemory(filename: "b.enc", ownerID: b)
            let pn = PhotoMemory(filename: "n.jpg")
            let signedOut = PhotoMemory.visible([pa, pb, pn], userId: nil)
            checkInt("photoSignedOutSeesOnlyUnowned",
                     (signedOut.count == 1 && signedOut[0] === pn) ? 1 : 0, 1)
            let asA = PhotoMemory.visible([pa, pb, pn], userId: a)
            checkInt("photoAccountSeesOwnNotOthers",
                     (asA.contains { $0 === pa } && !asA.contains { $0 === pb }) ? 1 : 0, 1)
        }

        // 7g) Catalog file: it loads, every entry is valid, and seeding inserts
        //     it once, keeps the user's own drinks, fills old rows' search keys
        //     and still applies the v7 corrections. Runs on its own in-memory
        //     store through DrinkDatabase.run, so the app's seed flag stays put.
        if let catalog = DrinkDatabase.loadCatalog() {
            let drinks = catalog.drinks
            checkInt("catalog_fileLoads", (catalog.version >= 8 && drinks.count >= 682) ? 1 : 0, 1)
            checkInt("catalog_hash", DrinkDatabase.catalogHash != nil ? 1 : 0, 1)
            let names = drinks.map(\.name)
            checkInt("catalog_uniqueNames", Set(names).count, names.count)
            let invalid = drinks.filter { d in
                DrinkCategory(rawValue: d.category) == nil || !(0...80).contains(d.abv)
                    || !(5...3000).contains(d.volumeML) || d.iconName.isEmpty || d.calories < 0
                    || (d.packages ?? []).contains { $0.ml < 100 || $0.label.isEmpty }
            }
            checkInt("catalog_validEntries", invalid.count, 0)
            for d in invalid.prefix(5) { print("SELFCHECK INFO catalog_invalid \(d.name)") }

            // Returns the container, not its mainContext: a context does not keep
            // its container alive, and inserting into an orphaned one killed the
            // app before SUMMARY.
            func catalogStore() -> ModelContainer? {
                try? ModelContainer(for: DrinkTemplate.self,
                                    configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            }
            func rows(_ name: String, in ctx: ModelContext) -> [DrinkTemplate] {
                (try? ctx.fetch(FetchDescriptor<DrinkTemplate>(predicate: #Predicate { $0.name == name }))) ?? []
            }
            if let store = catalogStore() {
                let ctx = store.mainContext
                DrinkDatabase.run(catalog, in: ctx)
                checkInt("catalog_seedInsertsAll", (try? ctx.fetchCount(FetchDescriptor<DrinkTemplate>())) ?? -1, drinks.count)
                DrinkDatabase.run(catalog, in: ctx)
                checkInt("catalog_seedIdempotent", (try? ctx.fetchCount(FetchDescriptor<DrinkTemplate>())) ?? -1, drinks.count)
                let guinness = rows("Guinness Draught", in: ctx).first
                checkInt("catalog_guinness", Int(guinness?.volume ?? 0), 440)
                checkInt("catalog_guinnessPackages", guinness?.packageVolumes == [440, 330] ? 1 : 0, 1)
                let all = (try? ctx.fetch(FetchDescriptor<DrinkTemplate>())) ?? []
                checkInt("catalog_searchKeys", all.filter { $0.searchKey != DrinkTemplate.searchKey($0.name) }.count, 0)
            }
            if let store = catalogStore() {
                let ctx = store.mainContext
                // A custom drink named like a catalog one, an old row without a
                // search key, and a v7-era Guinness (0,5 l) from the old catalog.
                ctx.insert(DrinkTemplate(name: "Augustiner Helle", category: .beer, volume: 330,
                                         abv: 5.2, calories: 140, isCustom: true))
                let old = DrinkTemplate(name: "Alter Eintrag", category: .beer, volume: 500, abv: 5, calories: 200)
                old.searchKey = ""
                ctx.insert(old)
                ctx.insert(DrinkTemplate(name: "Guinness Draught", category: .beer, volume: 500, abv: 4.2, calories: 190))
                DrinkDatabase.run(catalog, in: ctx)
                let augustiner = rows("Augustiner Helle", in: ctx)
                checkInt("catalog_customSameNameKept",
                         (augustiner.count == 1 && augustiner[0].volume == 330 && augustiner[0].isCustom) ? 1 : 0, 1)
                checkInt("catalog_backfillKey", rows("Alter Eintrag", in: ctx).first?.searchKey == "alter eintrag" ? 1 : 0, 1)
                let guinness = rows("Guinness Draught", in: ctx)
                checkInt("catalog_v7Correction", (guinness.count == 1 && guinness[0].volume == 440) ? 1 : 0, 1)
            }
        } else {
            checkInt("catalog_fileLoads", 0, 1)
        }
        let badFile = FileManager.default.temporaryDirectory.appendingPathComponent("selfcheck-catalog.json")
        try? Data("{".utf8).write(to: badFile)
        checkInt("catalog_badFileIsNil", DrinkDatabase.loadCatalog(from: badFile) == nil ? 1 : 0, 1)
        checkInt("catalog_missingFileIsNil", DrinkDatabase.loadCatalog(from: nil) == nil ? 1 : 0, 1)
        try? FileManager.default.removeItem(at: badFile)

        // 7h) Scale: 20.000 synthetic drinks in an in-memory store. Logged, not
        //     asserted: the measured numbers behind "how many drinks before the
        //     app slows down" (insert = first seed, fetch = Quick-Add opening,
        //     search = one keystroke that matches nothing, so a full scan).
        if let box = try? ModelContainer(for: DrinkTemplate.self,
                                         configurations: ModelConfiguration(isStoredInMemoryOnly: true)) {
            let ctx = box.mainContext
            let clock = ContinuousClock()
            func ms(_ d: Duration) -> Double {
                Double(d.components.seconds) * 1000 + Double(d.components.attoseconds) / 1e15
            }
            let insert = clock.measure {
                for i in 0..<20_000 {
                    ctx.insert(DrinkTemplate(name: "Marke \(i) Pils", category: .beer,
                                             volume: 500, abv: 5, calories: 210))
                }
                try? ctx.save()
            }
            var fetched: [DrinkTemplate] = []
            let fetch = clock.measure {
                fetched = (try? ctx.fetch(FetchDescriptor<DrinkTemplate>(
                    sortBy: [SortDescriptor(\.usageCount, order: .reverse)]))) ?? []
            }
            let queries = (0..<20).map { DrinkTemplate.searchKey("kein treffer \($0)") }
            var hits = 0
            let search = clock.measure {
                for q in queries { hits += fetched.lazy.filter { $0.matchKey.contains(q) }.prefix(50).count }
            }
            print(String(format: "DIAG catalog20k rows=%d insert_ms=%.0f fetch_ms=%.0f search_ms=%.1f hits=%d",
                         fetched.count, ms(insert), ms(fetch), ms(search) / 20, hits))
        }

        // 28) Token refresh, offline queue and history sync when something
        //     changes while a request is on its way (RuntimeSelfCheckNetwork).
        for r in await networkRaces() { checkInt(r.name, r.got, r.expected) }

        print("SELFCHECK SUMMARY pass=\(pass) fail=\(fail)")
    }
}
