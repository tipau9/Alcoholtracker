import Foundation
import SwiftData
import WidgetKit

// MARK: - HistorySyncService
//
// Backs up the on-device drinking history (drinks + day notes) to the signed-in
// Supabase account and restores it on a fresh install. The local SwiftData store
// is the source of truth: on each sync the local set is pushed (upsert) and, in
// the ongoing `.authoritative` mode, server rows that no longer exist locally are
// deleted so deletions propagate.
//
// Two safety exceptions never delete anything:
//   * Fresh device (empty local store, non-empty backup) -> rows are restored.
//   * First sync right after sign-in (`merge: true`) -> the account backup and
//     the device's current history are unioned, so signing into an existing
//     account never wipes either side.
//
// This is a single-account backup/restore model (the most recently synced device
// wins for deletions), not a live multi-device CRDT merge.

@MainActor
@Observable
final class HistorySyncService {

    private(set) var isSyncing = false
    private var syncingUserId: String?
    private(set) var lastSyncDate: Date?

    private let modelContext: ModelContext
    private let supabase: SupabaseService

    // yyyy-MM-dd in the device's calendar; round-trips DayNote.dayStart (a local
    // startOfDay) to the Postgres `date` column and back.
    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    /// Runs after an account-switch purge succeeded (resets in-memory state
    /// that lives outside SwiftData, such as unlocked achievements).
    var onAccountSwitch: (() -> Void)?

    init(modelContext: ModelContext, supabase: SupabaseService) {
        self.modelContext = modelContext
        self.supabase = supabase
    }

    /// Push local history to the account and reconcile. Pass `merge: true` for the
    /// first sync after a sign-in so the account backup is unioned with the device
    /// instead of one overwriting the other. Best-effort: any failure leaves local
    /// data intact and is retried on the next launch / foreground.
    func sync(merge: Bool = false) async {
        guard !isSyncing, let userId = supabase.session?.userId, supabase.isConfigured else { return }
        isSyncing = true
        syncingUserId = userId
        // Most syncs run while the app is being closed, or are still running then.
        let time = BackgroundTime("historySync")
        defer { isSyncing = false; syncingUserId = nil; time.end() }

        // The first account on this install adopts the local data right away
        // (not only after a successful sync), so ownership is never unset while
        // someone is signed in and a sign-out cannot hand it to the next account.
        if UserDefaults.standard.string(forKey: Self.lastUserKey) == nil {
            UserDefaults.standard.set(userId, forKey: Self.lastUserKey)
        }

        // Unowned photos belong to whoever owns the device data (the previous
        // account if a switch is pending): encrypt them for it before the purge.
        // After an account deletion nobody who can sign in owns them: they are
        // deleted with the rest of the purge, as the deletion dialog says.
        var photosSealed = true
        if let owner = UserDefaults.standard.string(forKey: Self.lastUserKey) {
            photosSealed = owner == Self.deletedOwner
                ? deleteUnownedPhotos()
                : encryptUnownedPhotos(for: owner)
        }

        // A different account on this device must never inherit or upload the
        // previous user's local data. Purge it so the new account starts from
        // its own backup (or fresh), and restore the new account's settings.
        let accountSwitched = !Self.ownsLocalData(userId)
        if accountSwitched {
            // Fail closed: if the old account's data could not be removed, sync
            // nothing (it would upload into the new account) and retry next time,
            // since lastUserKey still names the old account.
            // Also fail closed on photos: one left unowned would become visible
            // to the new account (and be sealed for it).
            guard photosSealed, purgeLocalUserData() else { return }
            onAccountSwitch?()
            // The device's data belongs to the new account from here on, even if
            // the sync below fails: a retry must not purge again (that would wipe
            // what the new user logged meanwhile), and switching back to the old
            // account must purge (or the new user's data would upload into it).
            UserDefaults.standard.set(userId, forKey: Self.lastUserKey)
            UserDefaults.standard.removeObject(forKey: Self.didInitialSyncKey)
            UserDefaults.standard.set(true, forKey: Self.pendingProfileRestoreKey)
        }
        // Survives a failed sync, so the retry still restores the account's profile.
        let forceProfileRestore = UserDefaults.standard.bool(forKey: Self.pendingProfileRestoreKey)

        // The very first successful sync on this install is always a union, so
        // upgrading an already-signed-in device never clobbers a backup another
        // device made. Authoritative (delete-propagating) syncs start afterwards.
        let firstSync = !UserDefaults.standard.bool(forKey: Self.didInitialSyncKey)
        let useMerge = merge || firstSync

        do {
            // Settings first: after an account switch the profile restore ends
            // the onboarding screen the purge put up, before the slower drink sync.
            try await syncSettings(forceProfileRestore: forceProfileRestore)
            try await syncDrinks(merge: useMerge)
            try await syncNotes(merge: useMerge)
            UserDefaults.standard.removeObject(forKey: Self.pendingProfileRestoreKey)
            UserDefaults.standard.set(true, forKey: Self.didInitialSyncKey)
            UserDefaults.standard.set(userId, forKey: Self.lastUserKey)
            lastSyncDate = Date()
        } catch {
            // Transient (network/server); retried next time.
        }
        // Aborted because another account signed in meanwhile: its own sync
        // (AuthGate's merge) was dropped by the isSyncing guard, so run it now
        // rather than leaving the purge and restore for the next launch.
        if let current = supabase.session?.userId, current != userId {
            Task { await sync(merge: true) }
        }
    }

    // Photos taken signed out, or before photos were encrypted, are plain
    // JPEGs without an owner. Encrypt each into a new file, save the rows,
    // then drop the plain files (or, if the save fails, the new ones).
    // Returns false if any photo is still unowned afterwards.
    private func encryptUnownedPhotos(for owner: String) -> Bool {
        guard let unowned = try? modelContext.fetch(FetchDescriptor<PhotoMemory>(
            predicate: #Predicate { $0.ownerID == nil })) else { return false }
        guard !unowned.isEmpty else { return true }
        var moved: [(plain: String, sealed: String)] = []
        var allSealed = true
        for photo in unowned {
            guard PhotoMemoryService.fileExists(photo.filename) else {
                // No file left to encrypt; the caption and BAC still go to the owner.
                photo.ownerID = owner
                continue
            }
            guard let sealed = PhotoMemoryService.encryptCopy(photo.filename, owner: owner) else {
                allSealed = false
                continue
            }
            moved.append((photo.filename, sealed))
            photo.filename = sealed
            photo.ownerID = owner
        }
        guard modelContext.saveLogged() else {
            modelContext.rollback()
            moved.forEach { PhotoMemoryService.delete($0.sealed) }
            return false
        }
        moved.forEach { PhotoMemoryService.delete($0.plain) }
        return allSealed
    }

    // Photos taken signed out after this device's account was deleted.
    // Returns false when the fetch or the save failed; nothing is deleted then.
    private func deleteUnownedPhotos() -> Bool {
        guard let unowned = try? modelContext.fetch(FetchDescriptor<PhotoMemory>(
            predicate: #Predicate { $0.ownerID == nil })) else { return false }
        guard !unowned.isEmpty else { return true }
        let files = unowned.map(\.filename)
        unowned.forEach { modelContext.delete($0) }
        guard modelContext.saveLogged() else {
            modelContext.rollback()
            return false
        }
        files.forEach { PhotoMemoryService.delete($0) }
        return true
    }

    // Deletes the signed-out user's on-device data before another account's
    // sync runs. The UserProfile is reset to defaults in place, not deleted
    // (views still hold it): body data, emergency contact and medications of
    // the previous account must never be uploaded as the new account's backup.
    // hasCompletedOnboarding goes false, so the new account restores its own
    // profile in syncSettings or runs onboarding.
    // Returns false when a fetch or the save failed; nothing is deleted then.
    private func purgeLocalUserData() -> Bool {
        do {
            let fresh = UserProfile()
            let defaults = ProfileBackup(fresh)
            for p in try modelContext.fetch(FetchDescriptor<UserProfile>()) {
                applyProfile(defaults, into: p)
                // Not in the backup, so applyProfile leaves them; still the old
                // account's choices ("Konservativ rechnen" is a safety setting).
                p.conservativeSafety = fresh.conservativeSafety
                p.conservativeEverywhere = fresh.conservativeEverywhere
                p.homeSectionOrderRaw = fresh.homeSectionOrderRaw
            }
            for d in try modelContext.fetch(FetchDescriptor<Drink>()) { modelContext.delete(d) }
            for n in try modelContext.fetch(FetchDescriptor<DayNote>()) { modelContext.delete(n) }
            for m in try modelContext.fetch(FetchDescriptor<CustomMix>()) { modelContext.delete(m) }
            for t in try modelContext.fetch(FetchDescriptor<DrinkTemplate>()) {
                // Custom drinks are the old account's; built-in usage counts
                // drive Home's favourites, so they reset too.
                if t.isCustom { modelContext.delete(t) } else { t.usageCount = 0 }
            }
            // PhotoMemory stays: each photo is encrypted for its own account and
            // hidden from any other (PhotoMemory.visible).
            // Local-only, never backed up, so not restorable: still the old
            // account's health log (meals also change the BAC curve), friends
            // (their codes would keep fetching their live BAC) and queued server
            // writes (publishBAC / updateSharing would run as the new account).
            for e in try modelContext.fetch(FetchDescriptor<VomitEvent>()) { modelContext.delete(e) }
            for e in try modelContext.fetch(FetchDescriptor<MealEvent>()) { modelContext.delete(e) }
            for e in try modelContext.fetch(FetchDescriptor<BreathalyzerReading>()) { modelContext.delete(e) }
            for c in try modelContext.fetch(FetchDescriptor<CrewMember>()) { modelContext.delete(c) }
            for o in try modelContext.fetch(FetchDescriptor<PendingSyncOperation>()) { modelContext.delete(o) }
        } catch {
            modelContext.rollback()
            return false
        }
        guard modelContext.saveLogged() else {
            modelContext.rollback()
            return false
        }
        WaterLog.clear()
        StomachLog.clear()
        HangoverLog.clear()
        ServingSizeMemory.clear()
        BottleMemory.clear()
        QuickMixSheet.clearLastMix()
        DrinkPaceMemory.clear()
        // Opt-in consent belongs to the account that gave it.
        UserDefaults.standard.removeObject(forKey: "shareAnonymousCityInsights")
        AchievementCatalog.totalJamsCreated = 0
        // The old account's widget snapshot, curve and Lock Screen / Live
        // Activity entries live in the App Group, not SwiftData: drop them all so
        // they are neither imported into the new account nor shown anywhere.
        SharedStateStore.clearAll()
        WidgetCenter.shared.reloadAllTimelines()
        LiveActivityService.shared.endAll()
        UserDefaults.standard.removeObject(forKey: Self.drinksFingerprintKey)
        UserDefaults.standard.removeObject(forKey: Self.notesFingerprintKey)
        return true
    }

    private static let didInitialSyncKey = "history.didInitialSync"
    nonisolated private static let lastUserKey = "history.lastSyncedUserId"
    private static let deletedOwner = "deleted-account"

    /// The signed-in account was deleted. Its remaining local data stays
    /// owned by nobody who can sign in, so the next account purges it instead
    /// of adopting it, and photos taken meanwhile are not sealed for it.
    static func accountDeleted(_ userId: String) {
        guard UserDefaults.standard.string(forKey: lastUserKey) == userId else { return }
        UserDefaults.standard.set(deletedOwner, forKey: lastUserKey)
    }

    // Network calls use the current session: if the user signed out and into
    // another account meanwhile, stop before this sync writes either way.
    private func ensureSameAccount() throws {
        guard supabase.session?.userId == syncingUserId else { throw CancellationError() }
    }

    /// true only once sync() has claimed the local data for this account; false
    /// before the first sync and while an account-switch purge is pending.
    /// Writes derived from local data (BAC publish, offline queue, achievements)
    /// must check it so the previous account's data never reaches this one.
    // nonisolated: PhotoMemory.visible (a @Model type, not main-actor) calls it.
    nonisolated static func ownsLocalData(_ userId: String) -> Bool {
        UserDefaults.standard.string(forKey: lastUserKey) == userId
    }
    private static let pendingProfileRestoreKey = "history.pendingProfileRestore"

    // MARK: Drinks

    private func syncDrinks(merge: Bool) async throws {
        let local = (try? modelContext.fetch(FetchDescriptor<Drink>())) ?? []

        // Skip the whole network round-trip when nothing changed locally since the
        // last successful sync (and this is not a login/restore merge). Adds and
        // deletes move the fingerprint; a pure edit to an existing drink does not,
        // so it rides along with the next add/delete or the next merge.
        let fingerprint = Self.fingerprint(count: local.count, maxDate: local.map(\.timestamp).max())
        if !merge, fingerprint == UserDefaults.standard.string(forKey: Self.drinksFingerprintKey) {
            return
        }

        // Everything needed from the models, read before the first await: a drink
        // deleted meanwhile would crash when read after it.
        let rows = local.map(drinkRow)
        let localIDs = Set(local.map(\.id))
        var syncedDates = local.map(\.timestamp)

        let remote = try await supabase.fetchDrinkHistory()
        try ensureSameAccount()

        if !rows.isEmpty {
            try await supabase.uploadDrinkHistory(rows)
            try ensureSameAccount()
        }

        // Import server rows we don't have locally when merging or restoring.
        if merge || rows.isEmpty {
            var imported = false
            for r in remote {
                guard let id = UUID(uuidString: r.id), !localIDs.contains(id) else { continue }
                insertDrink(from: r, id: id)
                syncedDates.append(r.consumedAt)
                imported = true
            }
            if imported { modelContext.saveLogged() }
        }

        // Ongoing authoritative mode: propagate local deletions to the server.
        if !merge, !rows.isEmpty {
            let stale = remote.compactMap { UUID(uuidString: $0.id) }.filter { !localIDs.contains($0) }
            try await supabase.deleteDrinkHistory(ids: stale)
            try ensureSameAccount()
        }

        // Fingerprint of what was actually uploaded or imported, not of the store
        // as it is now: a drink logged during this sync is not on the server yet,
        // and counting it here would make the next sync skip it.
        UserDefaults.standard.set(
            Self.fingerprint(count: syncedDates.count, maxDate: syncedDates.max()),
            forKey: Self.drinksFingerprintKey
        )
    }

    private static func fingerprint(count: Int, maxDate: Date?) -> String {
        "\(count):\(maxDate?.timeIntervalSinceReferenceDate ?? 0)"
    }

    private static let drinksFingerprintKey = "history.drinksFingerprint"
    private static let notesFingerprintKey = "history.notesFingerprint"

    private func drinkRow(_ d: Drink) -> [String: Any] {
        var row: [String: Any] = [
            "id": d.id.uuidString,
            "name": d.name,
            "volume": d.volume,
            "abv": d.abv,
            "calories": d.calories,
            "icon_name": d.iconName,
            "category": d.categoryRaw,
            "mixer_volume": d.mixerVolume,
            "mixer_water_content": d.mixerWaterContent,
            "drink_duration_minutes": d.drinkDurationMinutes,
            "consumed_at": Self.isoFormatter.string(from: d.timestamp),
        ]
        if let tid = d.templateID { row["template_id"] = tid.uuidString }
        return row
    }

    private func insertDrink(from r: SupabaseService.RemoteDrink, id: UUID) {
        let drink = Drink(
            name: r.name,
            volume: BarcodeService.sanitizedVolumeML(r.volume),
            abv: BarcodeService.sanitizedABV(r.abv),
            calories: r.calories,
            iconName: r.iconName,
            category: DrinkCategory(rawValue: r.category) ?? .other,
            timestamp: r.consumedAt,
            templateID: r.templateID.flatMap { UUID(uuidString: $0) },
            mixerVolume: r.mixerVolume,
            mixerWaterContent: r.mixerWaterContent
        )
        drink.id = id                              // preserve server identity for future upserts
        // Server rows are sanitized here; the launch repair no longer runs daily.
        drink.drinkDurationMinutes = r.drinkDurationMinutes.isFinite ? max(0, r.drinkDurationMinutes) : 0
        modelContext.insert(drink)
    }

    // MARK: Day notes

    private func syncNotes(merge: Bool) async throws {
        let local = (try? modelContext.fetch(FetchDescriptor<DayNote>())) ?? []

        // Same skip as syncDrinks. The mood sum is folded in so a mood change on
        // an existing day (which leaves count and date untouched) still syncs.
        var synced = local.map { (day: $0.dayStart, mood: $0.moodRaw) }
        if !merge, Self.notesFingerprint(synced) == UserDefaults.standard.string(forKey: Self.notesFingerprintKey) {
            return
        }

        // Read before the first await, and the fingerprint at the end covers
        // only these and the imported notes: see syncDrinks.
        let rows = local.map(noteRow)
        let localDays = Set(local.map { Self.dayFormatter.string(from: $0.dayStart) })

        let remote = try await supabase.fetchDayNotes()
        try ensureSameAccount()

        if !rows.isEmpty {
            try await supabase.uploadDayNotes(rows)
            try ensureSameAccount()
        }

        if merge || rows.isEmpty {
            var imported = false
            for r in remote where !localDays.contains(r.dayStart) {
                guard let day = Self.dayFormatter.date(from: r.dayStart) else { continue }
                let note = DayNote(dayStart: day, text: r.text, mood: DayMood(rawValue: r.mood) ?? .neutral)
                modelContext.insert(note)
                synced.append((day: note.dayStart, mood: note.moodRaw))
                imported = true
            }
            if imported { modelContext.saveLogged() }
        }

        if !merge, !rows.isEmpty {
            let stale = remote.map(\.dayStart).filter { !localDays.contains($0) }
            try await supabase.deleteDayNotes(days: stale)
            try ensureSameAccount()
        }

        UserDefaults.standard.set(Self.notesFingerprint(synced), forKey: Self.notesFingerprintKey)
    }

    private static func notesFingerprint(_ notes: [(day: Date, mood: Int)]) -> String {
        let maxDay = notes.map { $0.day }.max()?.timeIntervalSinceReferenceDate ?? 0
        let moodSum = notes.reduce(0) { $0 + $1.mood }
        return "\(notes.count):\(maxDay):\(moodSum)"
    }

    private func noteRow(_ n: DayNote) -> [String: Any] {
        [
            "day_start": Self.dayFormatter.string(from: n.dayStart),
            "text": n.text,
            "mood": n.moodRaw,
        ]
    }

    // MARK: Settings, water log, custom mixes & drinks (single JSON document)

    private static let blobEncoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let blobDecoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private func syncSettings(forceProfileRestore: Bool = false) async throws {
        let profile = (try? modelContext.fetch(FetchDescriptor<UserProfile>()))?.first
        let serverData = try await supabase.fetchUserBackup()
        try ensureSameAccount()
        let server = serverData.flatMap { try? Self.blobDecoder.decode(AccountBackup.self, from: $0) }

        var changed = false

        // 1. Profile / settings: restore from the account when this device hasn't
        //    been set up yet (fresh install) or a different account just signed in
        //    (forceProfileRestore). Otherwise an onboarded device keeps its own
        //    settings and pushes them as the backup.
        if let sp = server?.profile, sp.hasCompletedOnboarding,
           forceProfileRestore || !(profile?.hasCompletedOnboarding ?? false) {
            applyProfile(sp, into: profile)
            changed = true
        }

        // 2. Custom mixes & drinks: additive union so no creation is ever lost.
        if let server {
            if importMixes(server.customMixes) { changed = true }
            if importDrinks(server.customDrinks) { changed = true }
        }

        // 3. Water log: merge (higher count per day wins).
        if let water = server?.waterLog { WaterLog.merge(water) }
        if let mornings = server?.hangoverLog { HangoverLog.merge(mornings) }
        if let stomach = server?.stomachLog { StomachLog.merge(stomach) }

        if changed { modelContext.saveLogged() }

        // 4. Push the (possibly augmented) local state back as the backup.
        let backup = buildBackup(profile: (try? modelContext.fetch(FetchDescriptor<UserProfile>()))?.first)
        let object = try JSONSerialization.jsonObject(with: Self.blobEncoder.encode(backup))
        try await supabase.uploadUserBackup(object)
        try ensureSameAccount()
    }

    private func buildBackup(profile: UserProfile?) -> AccountBackup {
        let mixes = (try? modelContext.fetch(FetchDescriptor<CustomMix>())) ?? []
        let templates = (try? modelContext.fetch(FetchDescriptor<DrinkTemplate>(
            predicate: #Predicate { $0.isCustom }))) ?? []
        return AccountBackup(
            profile: profile.map { ProfileBackup($0) },
            waterLog: WaterLog.allEntries,
            hangoverLog: HangoverLog.allEntries,
            stomachLog: StomachLog.allEntries,
            customMixes: mixes.map {
                MixBackup(id: $0.id, name: $0.name, ingredients: $0.ingredients, createdAt: $0.createdAt)
            },
            customDrinks: templates.map { TemplateBackup($0) }
        )
    }

    private func applyProfile(_ b: ProfileBackup, into existing: UserProfile?) {
        let p: UserProfile
        if let existing {
            p = existing
        } else {
            p = UserProfile()
            modelContext.insert(p)
        }
        p.weight = b.weight
        p.height = b.height
        p.age = b.age
        p.birthDate = b.birthDate
        p.genderRaw = b.genderRaw
        p.eliminationRate = b.eliminationRate
        p.emergencyContactName = b.emergencyContactName
        p.emergencyContactPhone = b.emergencyContactPhone
        p.homeStyleRaw = b.homeStyleRaw
        p.activeWidgetsRaw = b.activeWidgetsRaw
        p.hideSessionEvents = b.hideSessionEvents
        p.largeText = b.largeText
        p.highContrast = b.highContrast
        p.reducedMotion = b.reducedMotion
        p.toleranceMode = b.toleranceMode
        p.warningThreshold = b.warningThreshold
        p.stomachStatusRaw = b.stomachStatusRaw
        p.statusSkinRaw = b.statusSkinRaw
        p.tipsyThreshold = b.tipsyThreshold
        p.drunkThreshold = b.drunkThreshold
        p.carefulThreshold = b.carefulThreshold
        p.dangerThreshold = b.dangerThreshold
        p.accentColorHex = b.accentColorHex
        p.sipVolumeML = b.sipVolumeML
        p.activeMedicationsRaw = b.activeMedicationsRaw
        p.healthKitEnabled = b.healthKitEnabled
        p.weeklyDrinkLimit = b.weeklyDrinkLimit
        p.soberDaysGoal = b.soberDaysGoal
        p.isProbationaryDriver = b.isProbationaryDriver
        p.drunkModeAuto = b.drunkModeAuto
        p.onboardingStepsCompleted = b.onboardingStepsCompleted
        p.hasCompletedOnboarding = b.hasCompletedOnboarding
    }

    private func importMixes(_ remote: [MixBackup]?) -> Bool {
        guard let remote, !remote.isEmpty else { return false }
        let existing = Set(((try? modelContext.fetch(FetchDescriptor<CustomMix>())) ?? []).map(\.id))
        var imported = false
        for m in remote where !existing.contains(m.id) {
            let mix = CustomMix(name: m.name, ingredients: m.ingredients)
            mix.id = m.id
            mix.createdAt = m.createdAt
            modelContext.insert(mix)
            imported = true
        }
        return imported
    }

    private func importDrinks(_ remote: [TemplateBackup]?) -> Bool {
        guard let remote, !remote.isEmpty else { return false }
        let existing = Set(((try? modelContext.fetch(FetchDescriptor<DrinkTemplate>())) ?? []).map(\.id))
        var imported = false
        for t in remote where !existing.contains(t.id) {
            let template = DrinkTemplate(
                name: t.name,
                category: DrinkCategory(rawValue: t.categoryRaw) ?? .other,
                volume: BarcodeService.sanitizedVolumeML(t.volume),
                abv: BarcodeService.sanitizedABV(t.abv),
                calories: t.calories,
                iconName: t.iconName,
                isCustom: true
            )
            template.id = t.id
            template.usageCount = t.usageCount
            template.barcode = t.barcode
            modelContext.insert(template)
            imported = true
        }
        return imported
    }
}

// MARK: - Backup document (encoded as the user_backup.data JSON blob)

struct AccountBackup: Codable {
    var profile: ProfileBackup?
    var waterLog: [String: Int]?
    // Morning-check answers (HangoverLog); optional, older backups lack it.
    var hangoverLog: [String: HangoverLog.Entry]?
    // Home "Magen" pick per night (StomachLog); optional, older backups lack it.
    var stomachLog: [String: String]?
    var customMixes: [MixBackup]?
    var customDrinks: [TemplateBackup]?
}

struct ProfileBackup: Codable {
    var weight: Double
    var height: Double
    var age: Int
    var birthDate: Date
    var genderRaw: String
    var eliminationRate: Double
    var emergencyContactName: String?
    var emergencyContactPhone: String?
    var homeStyleRaw: String
    var activeWidgetsRaw: String
    // Part of the widget choice (see UserProfile.activeWidgets); restored with it.
    var hideSessionEvents: Bool
    var largeText: Bool
    var highContrast: Bool
    var reducedMotion: Bool
    var toleranceMode: Bool
    var warningThreshold: Double
    var stomachStatusRaw: String
    var statusSkinRaw: String
    var tipsyThreshold: Double
    var drunkThreshold: Double
    var carefulThreshold: Double
    var dangerThreshold: Double
    var accentColorHex: String
    var sipVolumeML: Double
    var activeMedicationsRaw: String
    var healthKitEnabled: Bool
    var weeklyDrinkLimit: Int
    var soberDaysGoal: Int
    var isProbationaryDriver: Bool
    var drunkModeAuto: Bool
    var onboardingStepsCompleted: [String]
    var hasCompletedOnboarding: Bool

    init(_ p: UserProfile) {
        weight = p.weight
        height = p.height
        age = p.age
        birthDate = p.birthDate
        genderRaw = p.genderRaw
        eliminationRate = p.eliminationRate
        emergencyContactName = p.emergencyContactName
        emergencyContactPhone = p.emergencyContactPhone
        homeStyleRaw = p.homeStyleRaw
        activeWidgetsRaw = p.activeWidgetsRaw
        hideSessionEvents = p.hideSessionEvents
        largeText = p.largeText
        highContrast = p.highContrast
        reducedMotion = p.reducedMotion
        toleranceMode = p.toleranceMode
        warningThreshold = p.warningThreshold
        stomachStatusRaw = p.stomachStatusRaw
        statusSkinRaw = p.statusSkinRaw
        tipsyThreshold = p.tipsyThreshold
        drunkThreshold = p.drunkThreshold
        carefulThreshold = p.carefulThreshold
        dangerThreshold = p.dangerThreshold
        accentColorHex = p.accentColorHex
        sipVolumeML = p.sipVolumeML
        activeMedicationsRaw = p.activeMedicationsRaw
        healthKitEnabled = p.healthKitEnabled
        weeklyDrinkLimit = p.weeklyDrinkLimit
        soberDaysGoal = p.soberDaysGoal
        isProbationaryDriver = p.isProbationaryDriver
        drunkModeAuto = p.drunkModeAuto
        onboardingStepsCompleted = p.onboardingStepsCompleted
        hasCompletedOnboarding = p.hasCompletedOnboarding
    }

    // Tolerant decoding: every field falls back to the UserProfile default when
    // absent, so adding a new profile field in a later app version never makes an
    // older backup fail to decode (which would silently drop the whole restore).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func d<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? nil ?? fallback
        }
        weight = d(.weight, 70)
        height = d(.height, 175)
        age = d(.age, 25)
        birthDate = d(.birthDate, Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date())
        genderRaw = d(.genderRaw, "diverse")
        eliminationRate = d(.eliminationRate, 0.15)
        emergencyContactName = (try? c.decodeIfPresent(String.self, forKey: .emergencyContactName)) ?? nil
        emergencyContactPhone = (try? c.decodeIfPresent(String.self, forKey: .emergencyContactPhone)) ?? nil
        homeStyleRaw = d(.homeStyleRaw, "detailed")
        activeWidgetsRaw = d(.activeWidgetsRaw, "")
        hideSessionEvents = d(.hideSessionEvents, false)
        largeText = d(.largeText, false)
        highContrast = d(.highContrast, false)
        reducedMotion = d(.reducedMotion, false)
        toleranceMode = d(.toleranceMode, false)
        warningThreshold = d(.warningThreshold, 0.5)
        stomachStatusRaw = d(.stomachStatusRaw, "light")
        statusSkinRaw = d(.statusSkinRaw, "standard")
        tipsyThreshold = d(.tipsyThreshold, 0.01)
        drunkThreshold = d(.drunkThreshold, 0.30)
        carefulThreshold = d(.carefulThreshold, 0.80)
        dangerThreshold = d(.dangerThreshold, 1.50)
        accentColorHex = d(.accentColorHex, "C9802F")
        sipVolumeML = d(.sipVolumeML, 25)
        activeMedicationsRaw = d(.activeMedicationsRaw, "")
        healthKitEnabled = d(.healthKitEnabled, false)
        weeklyDrinkLimit = d(.weeklyDrinkLimit, 0)
        soberDaysGoal = d(.soberDaysGoal, 4)
        isProbationaryDriver = d(.isProbationaryDriver, false)
        drunkModeAuto = d(.drunkModeAuto, false)
        onboardingStepsCompleted = d(.onboardingStepsCompleted, [String]())
        hasCompletedOnboarding = d(.hasCompletedOnboarding, false)
    }
}

struct MixBackup: Codable {
    var id: UUID
    var name: String
    var ingredients: [MixIngredient]
    var createdAt: Date
}

struct TemplateBackup: Codable {
    var id: UUID
    var name: String
    var categoryRaw: String
    var volume: Double
    var abv: Double
    var calories: Int
    var iconName: String
    var usageCount: Int
    var barcode: String

    init(_ t: DrinkTemplate) {
        id = t.id
        name = t.name
        categoryRaw = t.categoryRaw
        volume = t.volume
        abv = t.abv
        calories = t.calories
        iconName = t.iconName
        usageCount = t.usageCount
        barcode = t.barcode
    }
}
