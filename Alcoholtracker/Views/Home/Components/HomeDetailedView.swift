import SwiftUI
import SwiftData
import Charts
import UIKit

// Split out of HomeView.swift; the widget editor lives in HomeWidgetEditor.swift.

// MARK: - Detailed Mode

struct DetailedHomeView: View {
    let session: SessionViewModel
    let alertCrew: [CrewMember]
    let favourites: [DrinkTemplate]
    let profile: UserProfile?
    @Binding var showAddDrink: Bool
    @Binding var showResetAlert: Bool
    @Binding var showEditSheet: Bool
    let onLongPressFavourite: (DrinkTemplate) -> Void
    let onEditDrink: (Drink) -> Void

    @Environment(SupabaseService.self) private var supabase
    @Environment(LocationService.self) private var locationService
    @Environment(WeatherProvider.self) private var weather

    @State private var showFullChart = false
    // 0 = top (hero full size), 1 = scrolled into the list (hero de-emphasised),
    // so attention shifts to the content below as you scroll.
    @State private var heroCollapse: CGFloat = 0

    private var heroScale: CGFloat { 1 - 0.12 * heroCollapse }
    private var heroOpacity: Double { 1 - 0.4 * Double(heroCollapse) }

    private var activeWidgets: [WidgetType] { profile?.activeWidgets ?? WidgetType.allCases }
    private var skin: StatusSkin { profile?.statusSkin ?? .standard }

    // Extra sweat loss (ml) from a warm night, fed into the water recommendation.
    // Uses the session span (first drink to now, capped at 6 h) as the time spent
    // out. Zero unless WeatherKit returned a warm temperature.
    private var weatherSweatML: Double {
        guard weather.isWarm, let temp = weather.currentTempC,
              let first = session.drinks.map(\.timestamp).min() else { return 0 }
        let hours = min(6, max(0, Date().timeIntervalSince(first) / 3600))
        return HydrationCalculator.heatSweatLossMl(tempC: temp, hours: hours)
    }

    // Memoised: computing this in body ran a full BAC integration on every scroll
    // frame, because body re-evaluates as heroCollapse changes. It only actually
    // changes when the BAC does, so it is refreshed from .task / .onChange instead.
    @State private var bacTrend: BACTrend = .stable

    // MARK: Widget editor (top-bar button or long press on the BAC display)

    @Environment(\.modelContext) private var modelContext
    @State private var widgetEditMode = false
    @State private var sectionOrder: [String] = DetailedHomeView.defaultSectionOrder

    // Section ids are WidgetType rawValues plus "grid" for the tile block.
    // The default order mirrors the layout the app always had, so an untouched
    // profile renders exactly as before.
    static let gridSectionID = "grid"
    static let defaultSectionOrder: [String] = [
        WidgetType.stomachStatus.rawValue,
        WidgetType.sessionEvents.rawValue,
        WidgetType.bacCurve.rawValue,
        WidgetType.milestone.rawValue,
        WidgetType.hydration.rawValue,
        gridSectionID,
        WidgetType.dayStats.rawValue,
        WidgetType.favStrip.rawValue,
        WidgetType.drinkHistory.rawValue,
        WidgetType.safetyActions.rawValue
    ]
    static let gridTiles: [WidgetType] = [.timeToLimit, .water, .calories, .drinkCount, .hangover]

    private func computeBACTrend() -> BACTrend {
        HomeBACTrendResolver.trend(
            currentBAC: session.currentBAC,
            drinks: session.drinks,
            profile: profile,
            stomachStatus: session.stomachStatus,
            vomitTimes: session.vomitTimes,
            mealEvents: session.mealEventValues
        )
    }

    var body: some View {
        // A real container (not Group): its modifiers must not be applied to each
        // branch, or onDisappear would fire when switching into the editor.
        ZStack {
            if widgetEditMode {
                HomeWidgetEditor(
                    profile: profile,
                    order: $sectionOrder,
                    onAppearance: { showEditSheet = true },
                    onDone: exitWidgetEdit
                )
                .transition(.opacity)
            } else {
                homeContent
                    .transition(.opacity)
            }
        }
        // Refresh the memoised trend only when the BAC actually changes, not on
        // every scroll frame (this body re-evaluates as heroCollapse animates).
        .task {
            bacTrend = computeBACTrend()
            sectionOrder = resolvedSectionOrder()
            hideLoneHangoverTileOnce()
        }
        .onChange(of: session.currentBAC) { _, _ in bacTrend = computeBACTrend() }
        .onChange(of: profile?.homeSectionOrderRaw) { _, _ in
            if !widgetEditMode { sectionOrder = resolvedSectionOrder() }
        }
        // Saved on every move, so a reorder survives the app being killed in
        // the background (onDisappear does not run then).
        .onChange(of: sectionOrder) { _, _ in
            if widgetEditMode { persistWidgetOrder() }
        }
        .onDisappear {
            persistWidgetEditIfNeeded()
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: widgetEditMode)
    }

    private var homeContent: some View {
        ZStack(alignment: Alignment.bottomTrailing) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    // Probe: tracks how far the content has scrolled so the hero
                    // can shrink/fade as the list comes into focus.
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: QAScrollOffsetPreferenceKey.self,
                            value: geo.frame(in: .named("homeScroll")).minY
                        )
                    }
                    .frame(height: 0)

                    HomeTopBar(
                        profile: profile,
                        onReset: { showResetAlert = true },
                        onEdit: enterWidgetEdit
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                    if !alertCrew.isEmpty {
                        CrewAlertBanner(members: alertCrew)
                            .padding(.horizontal, 16)
                            .padding(.top, 12)
                    }

                    BACDisplaySection(
                        bac: session.currentBAC,
                        status: session.bacStatus,
                        trend: bacTrend,
                        skin: skin
                    )
                    .scaleEffect(heroScale, anchor: .top)
                    .opacity(heroOpacity)
                    .padding(.top, 28)
                    .contentShape(Rectangle())
                    .onLongPressGesture(minimumDuration: 0.45, perform: enterWidgetEdit)

                    if let pacing = session.pacingWarning {
                        PacingHintBanner(message: pacing)
                            .padding(.horizontal, 16)
                            .padding(.top, 16)
                            .transition(.appBannerTop)
                    }

                    if let limit = profile?.weeklyDrinkLimit, limit > 0 {
                        WeeklyLimitCard(used: session.currentWeekDrinkCount, limit: limit)
                            .padding(.horizontal, 16)
                            .padding(.top, 16)
                    }

                    if session.drinks.isEmpty {
                        EmptyDrinkHint(onAdd: { showAddDrink = true })
                            .padding(.horizontal, 16)
                            .padding(.top, 16)
                    }

                    ForEach(sectionOrder, id: \.self) { id in
                        if isSectionActive(id) && sectionHasContent(id) {
                            sectionContent(id)
                        }
                    }

                    Text("Widmark-Schätzwert. Müdigkeit, Medikamente und individuelle Faktoren können stark abweichen. Kein Ersatz für einen Atemtest. Im Zweifel nicht fahren.")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextMuted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                        .padding(.top, 24)
                        .padding(.bottom, 110)
                }
            }
            .coordinateSpace(name: "homeScroll")
            .animation(.appSpring, value: session.pacingWarning)
            .onPreferenceChange(QAScrollOffsetPreferenceKey.self) { y in
                // y starts near 0 and goes negative as the content scrolls up.
                let t = min(max(-y / 150, 0), 1)
                withAnimation(.easeOut(duration: 0.12)) { heroCollapse = t }
            }

            FABButton(title: "Drink hinzufügen") { showAddDrink = true }
                .padding(.trailing, 24)
                .padding(.bottom, 32)
        }
    }

    // MARK: Widget sections (order-driven rendering)

    private var hasActiveGridTile: Bool {
        Self.gridTiles.contains { activeWidgets.contains($0) }
    }

    private func isSectionActive(_ id: String) -> Bool {
        if id == Self.gridSectionID { return hasActiveGridTile }
        guard let type = WidgetType(rawValue: id) else { return false }
        return activeWidgets.contains(type)
    }

    // Data-driven visibility on top of the on/off toggle (matches the previous
    // hardcoded conditions).
    private func sectionHasContent(_ id: String) -> Bool {
        switch id {
        case WidgetType.sessionEvents.rawValue: return session.drinks.contains { $0.abv > 0 }
        case WidgetType.bacCurve.rawValue:     return session.bacCurve.count > 1
        case WidgetType.favStrip.rawValue:     return !favourites.isEmpty
        case WidgetType.drinkHistory.rawValue: return !session.drinks.isEmpty
        default:                               return true
        }
    }

    @ViewBuilder
    private func sectionContent(_ id: String) -> some View {
        switch id {
        case WidgetType.stomachStatus.rawValue:
            StomachStatusPicker(session: session)
                .padding(.horizontal, 16)
                .padding(.top, 16)

        case WidgetType.sessionEvents.rawValue:
            VStack(spacing: 16) {
                MealActionCard(session: session)
                BreathalyzerCard(session: session)
                VomitActionCard(session: session)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

        case WidgetType.bacCurve.rawValue:
            BACCurveChartView(
                session: session,
                warningThreshold: profile?.warningThreshold ?? 0.5
            )
            .padding(.horizontal, 16)
            .padding(.top, 12)
            // Tap opens the full-screen interactive chart.
            .onTapGesture { showFullChart = true }
            .overlay(alignment: .topTrailing) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.appTextDim)
                    .padding(18)
            }
            .fullScreenCover(isPresented: $showFullChart) {
                FullScreenBACChart(session: session, profile: profile)
            }

        case WidgetType.milestone.rawValue:
            MilestoneCard(session: session, profile: profile)
                .padding(.horizontal, 16)
                .padding(.top, 16)

        case WidgetType.hydration.rawValue:
            HydrationWidget(
                drinks: session.drinks,
                profile: profile,
                extraSweatML: weatherSweatML,
                vomitCount: session.vomitEvents.count
            )
            .padding(.horizontal, 16)
            .padding(.top, 20)

        case Self.gridSectionID:
            HomeWidgetGrid(session: session, active: activeWidgets, extraSweatML: weatherSweatML)
                .padding(.horizontal, 16)
                .padding(.top, 20)

        case WidgetType.dayStats.rawValue:
            DayStatsCard(session: session)
                .padding(.horizontal, 16)
                .padding(.top, 20)

        case WidgetType.favStrip.rawValue:
            FavouritesStrip(
                templates: favourites,
                onAdd: { template in
                    // Remembered size, else one serving (never a whole bottle).
                    let drink = Drink.from(
                        template: template,
                        volume: ServingSizeMemory.startVolume(for: template))
                    if session.addDrink(drink) { pingCity(drink) }
                },
                onLongPress: onLongPressFavourite
            )
            .padding(.top, 20)

        case WidgetType.drinkHistory.rawValue:
            DrinkHistorySection(session: session, onEdit: onEditDrink)
                .padding(.horizontal, 16)
                .padding(.top, 20)

        case WidgetType.safetyActions.rawValue:
            SafetyActionsCard(profile: profile)
                .padding(.horizontal, 16)
                .padding(.top, 20)

        default:
            EmptyView()
        }
    }

    private func resolvedSectionOrder() -> [String] {
        Self.mergedOrder(stored: profile?.homeSectionOrder ?? [])
    }

    /// The stored order with unknown ids dropped and ids it lacks (sections
    /// added in an update) inserted where the default order has them: before
    /// the first already placed section that follows them there.
    static func mergedOrder(stored: [String]) -> [String] {
        var order = stored.filter { defaultSectionOrder.contains($0) }
        for (index, id) in defaultSectionOrder.enumerated() where !order.contains(id) {
            let followers = defaultSectionOrder[(index + 1)...]
            let position = order.firstIndex { followers.contains($0) } ?? order.count
            order.insert(id, at: position)
        }
        return order
    }

    /// The hangover tile used to show only inside the block of the four other
    /// tiles. Whoever had switched those four off saw no tiles at all; now that
    /// it is a tile of its own, it must not pop up alone after the update.
    private func hideLoneHangoverTileOnce() {
        let key = "home.hangoverTileStandalone_v1"
        guard let profile, !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        let active = profile.activeWidgets
        let oldTiles: [WidgetType] = [.timeToLimit, .water, .calories, .drinkCount]
        guard active.contains(.hangover), !active.contains(where: oldTiles.contains) else { return }
        profile.activeWidgets = active.filter { $0 != .hangover }
        modelContext.saveLogged()
    }

    private func enterWidgetEdit() {
        sectionOrder = resolvedSectionOrder()
        withAnimation(.snappy(duration: 0.3)) { widgetEditMode = true }
    }

    private func exitWidgetEdit() {
        withAnimation(.snappy(duration: 0.3)) { widgetEditMode = false }
        persistWidgetOrder()
    }

    // Leaving Home (another tab) while editing keeps what was set.
    private func persistWidgetEditIfNeeded() {
        guard widgetEditMode else { return }
        widgetEditMode = false
        persistWidgetOrder()
    }

    private func persistWidgetOrder() {
        guard profile?.homeSectionOrder != sectionOrder else { return }
        profile?.homeSectionOrder = sectionOrder
        modelContext.saveLogged()
    }

    private func pingCity(_ drink: Drink) {
        pingCityTrend(drink: drink, session: session, supabase: supabase, location: locationService)
    }
}
