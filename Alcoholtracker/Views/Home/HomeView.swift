import SwiftUI
import SwiftData
import Charts
import UIKit

// MARK: - Shared helpers

// Anonymous city trend ping, opt-in via "shareAnonymousCityInsights". Shared by
// the home root and the detailed mode, which both log drinks. Main-actor bound
// like its callers: the services it reads are @MainActor.
@MainActor
func pingCityTrend(
    drink: Drink,
    session: SessionViewModel,
    supabase: SupabaseService,
    location: LocationService
) {
    guard UserDefaults.standard.bool(forKey: "shareAnonymousCityInsights") else { return }
    guard let city = location.currentCity else { return }
    let sessionMinutes = Int(Date().timeIntervalSince(
        session.drinks.map(\.timestamp).min() ?? drink.timestamp
    ) / 60)
    Task {
        await supabase.pingCityDrink(
            city: city,
            drinkName: drink.name,
            category: drink.categoryRaw,
            currentBAC: session.currentBAC,
            sessionDurationMinutes: sessionMinutes,
            drinkDurationMinutes: Int(drink.effectiveDrinkDurationMinutes.rounded())
        )
    }
}

// Orientation band around the app estimate, shown next to a breathalyser
// reading: +/- (0,10 plus 18 % of the value), never below zero.
func breathalyzerEstimateRange(bac: Double) -> String {
    let uncertainty = 0.10 + bac * 0.18
    return "\(max(0, bac - uncertainty).permilleString)–\((bac + uncertainty).permilleString)"
}

// The standard promille card: filled surface, rounded corners, hairline border.
extension View {
    func homeCard(_ cornerRadius: CGFloat, lineWidth: CGFloat = 0.5) -> some View {
        background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(Color.appBorder, lineWidth: lineWidth)
            )
    }
}

// MARK: - HomeView

struct HomeView: View {

    @Query private var profiles: [UserProfile]
    @Query private var crewMembers: [CrewMember]
    // Home only pages in the last few days of drinks (for the mood prompt and as
    // the change trigger). The full history is scanned transiently inside the
    // achievement task, not held in view state and re-diffed on every BAC tick.
    @Query private var recentDrinks: [Drink]
    // Meals move the absorption curve just like drinks do, so a meal deleted or
    // edited in the history tab has to re-trigger the session reload below.
    @Query private var recentMeals: [MealEvent]
    // Only for the "Schnell hinzufügen" strip (favourites of the last 30 days).
    @Query private var monthDrinks: [Drink]
    @Query private var allNotes: [DayNote]
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let cutoff = Calendar.current.date(byAdding: .day, value: -3, to: Date()) ?? .distantPast
        _recentDrinks = Query(filter: #Predicate { $0.timestamp >= cutoff }, sort: \.timestamp)
        _recentMeals = Query(filter: #Predicate { $0.timestamp >= cutoff }, sort: \.timestamp)
        let monthCutoff = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? .distantPast
        _monthDrinks = Query(filter: #Predicate { $0.timestamp >= monthCutoff }, sort: \.timestamp)
    }
    @Environment(SupabaseService.self) private var supabase
    @Environment(AchievementService.self) private var achievements
    @Environment(HealthKitService.self) private var health
    @Environment(JamService.self) private var jamService
    @Environment(LocationService.self) private var locationService
    @Environment(OfflineSyncService.self) private var offlineSync
    @State private var session = SessionViewModel()
    // Throttle for the friend-BAC publish: currentBAC ticks every 30s while a
    // session is live, so publishing on every tick floods the backend and drains
    // the battery. Track the last published value/time to rate-limit it.
    @State private var lastPublishedBAC: Double = -1
    @State private var lastPublishAt: Date = .distantPast
    @State private var showAddDrink = false
    @State private var showResetAlert = false
    @State private var showSaveFailed = false
    @State private var heldSaveFailure = false
    @State private var showEditSheet = false
    @State private var amountTemplate: DrinkTemplate? = nil
    @State private var editingDrink: Drink? = nil
    @State private var showUnlockToast = false
    @State private var showMoodPrompt = false
    @State private var moodPromptAsksFeeling = false
    @State private var undoDismissTask: Task<Void, Never>? = nil
    @State private var configureTask: Task<Void, Never>? = nil
    // Lets the user drop back to the normal home for this session even while the
    // BAC is still high; re-arms once they sober back under the threshold.
    @State private var drunkModeDismissed = false

    private var profile: UserProfile? { profiles.first }

    // Drunk-Mode: auto-simplify the home above the "careful" threshold.
    private var isDrunkMode: Bool {
        session.isDrunkModeActive(profile: profile, dismissed: drunkModeDismissed)
    }

    // Composite key of BAC-relevant fields -- configure() only re-runs when one of these changes.
    private var bacConfigureKey: String {
        guard let p = profile else { return "" }
        return [
            p.bacProjectionKey,
            p.stomachStatusRaw,
            p.conservativeEverywhere.description
        ].joined(separator: "|")
    }

    private var alertCrew: [CrewMember] {
        crewMembers.filter { !$0.isHome && $0.careScore >= 40 }
    }

    // Same source as the add sheet's Favoriten (last 30 days), so a new user sees
    // no strip instead of four random catalog drinks.
    // Fetches only the templates of those drinks, not the whole catalog; runs
    // with every render, so a drink just logged counts at once.
    private var topFavourites: [DrinkTemplate] {
        let ids = Array(Set(monthDrinks.compactMap(\.templateID)))
        guard !ids.isEmpty else { return [] }
        let templates = (try? context.fetch(FetchDescriptor<DrinkTemplate>(
            predicate: #Predicate { ids.contains($0.id) }))) ?? []
        return DrinkTemplate.favourites(from: templates, drinks: monthDrinks, limit: 4)
    }

    // MARK: Morning mood prompt

    private var yesterdayLogical: Date {
        let cal = Calendar.current
        let today = cal.logicalDay(for: Date())
        return cal.date(byAdding: .day, value: -1, to: today) ?? today
    }

    private var moodPromptDismissKey: String {
        "moodPromptDismissed_\(Int(yesterdayLogical.timeIntervalSinceReferenceDate))"
    }

    // Also hides the card again: the morning check may have been answered from
    // the notification while the app was in the background.
    private func evaluateMoodPrompt() {
        let cal = Calendar.current
        let day = yesterdayLogical
        let hadAlcohol = recentDrinks.contains {
            $0.abv > 0.01 && cal.logicalDay(for: $0.timestamp) == day
        }
        let needsFeeling = HangoverLog.entry(forDay: day) == nil
        let needsMood = yesterdayMood == .neutral
        let show = hadAlcohol && (needsFeeling || needsMood)
            && !UserDefaults.standard.bool(forKey: moodPromptDismissKey)
        moodPromptAsksFeeling = needsFeeling
        guard show != showMoodPrompt else { return }
        withAnimation(.appSpring) { showMoodPrompt = show }
    }

    private var yesterdayMood: DayMood {
        let day = yesterdayLogical
        return allNotes.first { Calendar.current.isDate($0.dayStart, inSameDayAs: day) }?.mood ?? .neutral
    }

    private func saveFeelingForYesterday(_ feeling: MorningFeeling) {
        let cal = Calendar.current
        let day = yesterdayLogical
        // The night remembered while drinking; computed from the drinks if it
        // was logged elsewhere (another device, before this version).
        let night = HangoverLog.night(forKey: HangoverLog.key(forDay: day)) ?? profile.flatMap { p in
            HangoverPredictor.night(
                drinks: recentDrinks.filter { cal.logicalDay(for: $0.timestamp) == day },
                profile: p
            )
        }
        HangoverLog.record(feeling, forDay: day, night: night)
        if yesterdayMood == .neutral {
            withAnimation(.appSpring) { moodPromptAsksFeeling = false }
        } else {
            UserDefaults.standard.set(true, forKey: moodPromptDismissKey)
            withAnimation(.appSpring) { showMoodPrompt = false }
        }
    }

    private func saveMoodForYesterday(_ mood: DayMood) {
        let cal = Calendar.current
        let day = yesterdayLogical
        if let note = allNotes.first(where: { cal.isDate($0.dayStart, inSameDayAs: day) }) {
            note.mood = mood
        } else {
            context.insert(DayNote(dayStart: day, text: "", mood: mood))
        }
        context.saveLogged()
        UserDefaults.standard.set(true, forKey: moodPromptDismissKey)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.appSpring) { showMoodPrompt = false }
    }

    private func configureSession(profile: UserProfile, debounce: Bool) {
        configureTask?.cancel()
        configureTask = Task { @MainActor in
            if debounce {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
            }
            session.configure(profile: profile, context: context)
        }
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            if isDrunkMode {
                DrunkHomeView(
                    session: session,
                    profile: profile,
                    showAddDrink: $showAddDrink,
                    onExit: {
                        withAnimation(.appSpring) { drunkModeDismissed = true }
                    }
                )
            } else if (profile?.homeStyle ?? .detailed) == .minimal {
                MinimalHomeView(session: session, showAddDrink: $showAddDrink, skin: profile?.statusSkin ?? .standard)
            } else {
                DetailedHomeView(
                    session: session,
                    alertCrew: alertCrew,
                    favourites: topFavourites,
                    profile: profile,
                    showAddDrink: $showAddDrink,
                    showResetAlert: $showResetAlert,
                    showEditSheet: $showEditSheet,
                    onLongPressFavourite: { amountTemplate = $0 },
                    onEditDrink: { editingDrink = $0 }
                )
            }

            if showMoodPrompt {
                VStack {
                    MorningMoodPrompt(
                        askFeeling: moodPromptAsksFeeling,
                        onFeeling: { saveFeelingForYesterday($0) },
                        onSelect: { saveMoodForYesterday($0) },
                        onDismiss: {
                            UserDefaults.standard.set(true, forKey: moodPromptDismissKey)
                            withAnimation(.appSpring) { showMoodPrompt = false }
                        }
                    )
                    .padding(.top, 8)
                    Spacer()
                }
                .transition(.appBannerTop)
                .zIndex(35)
            }

            // Sip counter overlay -- replaces bottom area while counting
            if session.activeSipDrink != nil {
                VStack {
                    Spacer()
                    SipCounterView(session: session, profile: profile)
                        .padding(.bottom, 20)
                }
                .transition(.appToastBottom)
                .zIndex(45)
            }

            if let undoLabel = session.undoLabel, session.activeSipDrink == nil, !showUnlockToast {
                VStack {
                    Spacer()
                    UndoSnackbar(label: undoLabel) {
                        undoDismissTask?.cancel()
                        session.performUndo()
                    }
                    .padding(.bottom, 24)
                }
                .transition(.appToastBottom)
                .zIndex(47)
            }

            if showUnlockToast, let first = achievements.newlyUnlocked.first {
                VStack {
                    Spacer()
                    AchievementUnlockToast(
                        achievement: first,
                        count: achievements.newlyUnlocked.count,
                        onDismiss: {
                            withAnimation(.appSpring) { showUnlockToast = false }
                            achievements.acknowledgeUnlocks()
                        }
                    )
                    .padding(.bottom, 24)
                }
                .transition(.appToastBottom)
                .zIndex(50)
            }
        }
        .animation(.appSpring, value: showUnlockToast)
        .animation(.appSpring, value: session.undoVersion)
        .animation(.appSpring, value: session.activeSipDrink != nil)
        .task {
            if let p = profile {
                session.healthKit = health
                configureSession(profile: p, debounce: false)
            }
            evaluateMoodPrompt()
            // Live Activity / Lock Screen taps are imported by this session.
            SharedStateStore.onQueued = { [session] in await session.importQueued() }
        }
        .onChange(of: session.undoVersion) { _, _ in
            // Restart the auto-hide window whenever a new undoable action appears.
            undoDismissTask?.cancel()
            undoDismissTask = Task {
                try? await Task.sleep(for: .seconds(6))
                guard !Task.isCancelled else { return }
                withAnimation(.appSpring) { session.clearUndo() }
            }
        }
        .onChange(of: bacConfigureKey) { _, _ in
            if let p = profile {
                session.healthKit = health
                configureSession(profile: p, debounce: true)
            }
        }
        // Adds outside a sheet (favourites, duplicate, sip counter) alert here.
        // Sheet adds park the failure first (holdSaveFailure), so this does not
        // fire under a sheet, where SwiftUI would drop the alert.
        .onChange(of: session.saveFailed) { _, failed in
            guard failed else { return }
            session.saveFailed = false
            showSaveFailed = true
        }
        .alert("Drink nicht gespeichert", isPresented: $showSaveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Der Drink konnte nicht gespeichert werden. Bitte versuch es nochmal.")
        }
        .alert("Sitzung zurücksetzen?", isPresented: $showResetAlert) {
            Button("Zurücksetzen", role: .destructive) { session.resetSession() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Alle heutigen Drinks werden gelöscht.")
        }
        .sheet(isPresented: $showAddDrink, onDismiss: releaseSaveFailure) {
            QuickAddSheet(
                profile: profile,
                onAdd: { drink in
                    if session.addDrink(drink) { pingCity(drink) }
                    holdSaveFailure()
                },
                onBottleDrink: { template, size, start, current, startTime in
                    if session.addBottleDrink(template: template, bottleSize: size,
                                              startLevel: start, currentLevel: current,
                                              timestamp: startTime),
                       let added = session.drinks.last {
                        pingCity(added)
                    }
                    holdSaveFailure()
                },
                onStartSipCounter: { template in
                    session.startSipCounter(for: template)
                }
            )
        }
        .sheet(isPresented: $showEditSheet) {
            if let p = profile {
                HomeEditSheet(profile: p)
            }
        }
        .sheet(item: $amountTemplate, onDismiss: releaseSaveFailure) { template in
            AmountInputSheet(template: template, profile: profile) { drink in
                if session.addDrink(drink) { pingCity(drink) }
                holdSaveFailure()
            }
        }
        .sheet(item: $editingDrink) { drink in
            DrinkEditSheet(
                drink: drink,
                profile: profile,
                onSave: { vol, ts, duration in
                    session.updateDrink(drink, volume: vol, timestamp: ts, durationMinutes: duration)
                },
                onDelete: { session.removeDrink(drink, recordUndo: true) }
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            // A .task(id:) only refires when recentDrinks changes; an app left
            // open overnight never crosses that trigger, so the 06:00 logical-
            // day cut never re-runs on its own. Force it on foreground return.
            // Lock Screen / Live Activity drinks logged while away are imported
            // here too (not only on launch), so the background refresh, which
            // waits for them, does not stay frozen until the next cold start.
            if newPhase == .active {
                session.consumePendingWidgetDrinks()
                session.loadTodaysDrinks(force: true)
                evaluateMoodPrompt()
            }
        }
        .onChange(of: session.currentBAC) { _, bac in
            jamService.myCurrentBAC = bac
            // Re-arm drunk-mode once back under the threshold.
            if bac < (profile?.carefulThreshold ?? 0.8) { drunkModeDismissed = false }
            guard supabase.isSignedIn else { return }
            publishBACThrottled(bac)
        }
        .task(id: recentDrinks.map {
            "\($0.id.uuidString)|\($0.timestamp.timeIntervalSinceReferenceDate)|\($0.volume)|\($0.abv)|\($0.drinkDurationMinutes)|\($0.categoryRaw)"
        } + recentMeals.map {
            "m|\($0.id.uuidString)|\($0.timestamp.timeIntervalSinceReferenceDate)|\($0.impactRaw)"
        }) {
            // Keep the session in sync with edits made outside it (history tab,
            // widget quick-add) so home BAC never shows stale data.
            session.loadTodaysDrinks()
            // Achievements need the whole history (lifetime counts, streaks) and
            // every photo; fetch both on demand here instead of holding them in
            // view state, where any change re-rendered Home.
            let allDrinks = (try? context.fetch(FetchDescriptor<Drink>())) ?? []
            // Only this account's photos count (another account's stay hidden).
            let allPhotos = PhotoMemory.visible(
                (try? context.fetch(FetchDescriptor<PhotoMemory>())) ?? [],
                userId: supabase.session?.userId)
            // Only "first_custom" looks at templates, and only at custom ones.
            let customTemplates = (try? context.fetch(FetchDescriptor<DrinkTemplate>(
                predicate: #Predicate { $0.isCustom }))) ?? []
            await achievements.evaluate(
                drinks: allDrinks, templates: customTemplates,
                crew: crewMembers, photos: allPhotos,
                profile: profile
            )
        }
        .onChange(of: achievements.newlyUnlocked.count) { _, count in
            guard count > 0 else { return }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            if !showUnlockToast {
                withAnimation(.appSpring) {
                    showUnlockToast = true
                }
                // Auto-hide after 3 s -- but do NOT acknowledgeUnlocks here;
                // onDismiss (user tap) handles it so concurrent unlocks are not lost.
                Task {
                    try? await Task.sleep(for: .seconds(3))
                    withAnimation(.appSpring) { showUnlockToast = false }
                }
            }
        }
        // Last, so every sheet above previews on the live session.
        .environment(\.bacSession, session.bacProjectionInput)
    }

    // Publishes the BAC to the backend at most once every 2 minutes, plus
    // immediately on a >= 0.05 permille move or a sober transition, so friends
    // still see meaningful changes promptly without a PATCH on every 30s timer
    // tick. If the network call fails (offline) the value is queued through the
    // offline sync service instead of being silently dropped.
    private func publishBACThrottled(_ bac: Double) {
        // Until sync() has claimed (or, after an account switch, purged) the
        // local data, this BAC may be the previous account's.
        guard let uid = supabase.session?.userId, HistorySyncService.ownsLocalData(uid) else { return }
        let crossedSober = (bac <= 0.001) != (lastPublishedBAC <= 0.001)
        let movedEnough  = abs(bac - lastPublishedBAC) >= 0.05
        let intervalDue  = Date().timeIntervalSince(lastPublishAt) >= 120
        guard crossedSober || movedEnough || intervalDue else { return }
        lastPublishedBAC = bac
        let startedAt = Date()
        lastPublishAt = startedAt
        let rate = profile?.effectiveEliminationRate ?? 0.15
        Task {
            // The account may switch while this task waits to run or awaits
            // the network: never send or queue this BAC as another account.
            guard supabase.session?.userId == uid else { return }
            var sent = true
            do { try await supabase.publishBAC(bac) } catch { sent = false }
            // Only the newest publish may touch the queue: an older one that
            // times out late would put an outdated BAC back into it.
            guard supabase.session?.userId == uid, lastPublishAt == startedAt else { return }
            if sent {
                // A value queued earlier is outdated now. Left in place, the next
                // sync would replay it over this one and friends could see
                // "Fahrbereit" for someone who is not.
                offlineSync.discardQueuedBAC()
            } else {
                offlineSync.enqueueBACPublish(bac: bac, eliminationRate: rate)
            }
        }
    }

    // A failed add inside a sheet: clear the flag in the same update (so the
    // onChange above never sees it) and alert once the sheet is gone.
    private func holdSaveFailure() {
        guard session.saveFailed else { return }
        session.saveFailed = false
        heldSaveFailure = true
    }

    private func releaseSaveFailure() {
        guard heldSaveFailure else { return }
        heldSaveFailure = false
        showSaveFailed = true
    }

    private func pingCity(_ drink: Drink) {
        pingCityTrend(drink: drink, session: session, supabase: supabase, location: locationService)
    }
}

// MARK: - Preview

#Preview("Detailliert") {
    HomeView()
        .modelContainer(PersistenceController.preview.container)
        .preferredColorScheme(.dark)
}
