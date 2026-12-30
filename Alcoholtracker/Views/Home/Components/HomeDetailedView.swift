import SwiftUI
import SwiftData
import Charts
import UIKit

// Split out of HomeView.swift unchanged; only `private` on the top-level
// types was dropped so the files can see each other.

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

    // MARK: In-place widget edit mode (long-press on the BAC display)

    @Environment(\.modelContext) private var modelContext
    @State private var widgetEditMode = false
    @State private var jiggle = false
    @State private var sectionOrder: [String] = DetailedHomeView.defaultSectionOrder
    @State private var sectionFrames: [String: CGRect] = [:]
    @State private var draggingSection: String? = nil
    @State private var dragSectionFrames: [String: CGRect] = [:]
    @State private var dragInitialOrder: [String] = []
    @State private var dragTranslation: CGFloat = 0
    @State private var dragCompensation: CGFloat = 0

    // Section ids are WidgetType rawValues plus "grid" for the 2x2 tile block.
    // The default order mirrors the layout the app always had, so an untouched
    // profile renders exactly as before.
    static let gridSectionID = "grid"
    static let defaultSectionOrder: [String] = [
        WidgetType.bacCurve.rawValue,
        WidgetType.milestone.rawValue,
        WidgetType.hydration.rawValue,
        gridSectionID,
        WidgetType.dayStats.rawValue,
        WidgetType.favStrip.rawValue,
        WidgetType.drinkHistory.rawValue,
        WidgetType.safetyActions.rawValue
    ]
    private static let gridTiles: [WidgetType] = [.timeToLimit, .water, .calories, .drinkCount]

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

                    if widgetEditMode {
                        HStack(spacing: 12) {
                            SectionLabel(text: "WIDGETS ANPASSEN")
                            Spacer()
                            Button(action: exitWidgetEdit) {
                                Text("Fertig")
                                    .font(.appCaptionBold)
                                    .foregroundStyle(Color.appBackground)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(Color.appAccent)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                    } else {
                        HomeTopBar(
                            profile: profile,
                            onReset: { showResetAlert = true },
                            onEdit: { showEditSheet = true }
                        )
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                    }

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
                    .onLongPressGesture(minimumDuration: 0.45) {
                        if !widgetEditMode { enterWidgetEdit() }
                    }
                    .overlay(alignment: .top) {
                        if widgetEditMode {
                            HStack(spacing: 4) {
                                Image(systemName: "lock.fill")
                                Text("Immer sichtbar")
                            }
                            .font(.appMicro)
                            .foregroundStyle(Color.appTextMuted)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.appCard)
                            .clipShape(Capsule())
                            .overlay(Capsule().strokeBorder(Color.appBorder, lineWidth: 0.5))
                            .padding(.top, 12)
                        }
                    }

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

                    if activeWidgets.contains(.stomachStatus) {
                        StomachStatusPicker(session: session)
                            .padding(.horizontal, 16)
                            .padding(.top, 16)
                    }

                    if !session.drinks.isEmpty {
                        MealActionCard(session: session)
                            .padding(.horizontal, 16)
                            .padding(.top, 16)

                        BreathalyzerCard(session: session)
                            .padding(.horizontal, 16)
                            .padding(.top, 16)

                        VomitActionCard(session: session)
                            .padding(.horizontal, 16)
                            .padding(.top, 16)
                    }

                    ForEach(sectionOrder, id: \.self) { id in
                        sectionView(for: id)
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
            .scrollDisabled(draggingSection != nil)
            .animation(.appSpring, value: session.pacingWarning)
            .onPreferenceChange(QAScrollOffsetPreferenceKey.self) { y in
                guard draggingSection == nil else { return }
                // y starts near 0 and goes negative as the content scrolls up.
                let t = min(max(-y / 150, 0), 1)
                withAnimation(.easeOut(duration: 0.12)) { heroCollapse = t }
            }

            if !widgetEditMode {
                FABButton(title: "Drink hinzufügen") { showAddDrink = true }
                    .padding(.trailing, 24)
                    .padding(.bottom, 32)
            }
        }
        // Refresh the memoised trend only when the BAC actually changes, not on
        // every scroll frame (this body re-evaluates as heroCollapse animates).
        .task {
            bacTrend = computeBACTrend()
            sectionOrder = resolvedSectionOrder()
        }
        .onChange(of: session.currentBAC) { _, _ in bacTrend = computeBACTrend() }
        .onChange(of: profile?.homeSectionOrderRaw) { _, _ in
            if !widgetEditMode { sectionOrder = resolvedSectionOrder() }
        }
        .onPreferenceChange(SectionFramePreferenceKey.self) { sectionFrames = $0 }
        .onDisappear {
            persistWidgetEditIfNeeded()
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: widgetEditMode)
    }

    // MARK: Widget sections (order-driven rendering + in-place edit)

    private var hasActiveGridTile: Bool {
        Self.gridTiles.contains { activeWidgets.contains($0) }
    }

    private func isSectionActive(_ id: String) -> Bool {
        if id == Self.gridSectionID { return hasActiveGridTile }
        guard let type = WidgetType(rawValue: id) else { return false }
        return activeWidgets.contains(type)
    }

    // Data-driven visibility on top of the on/off toggle (matches the previous
    // hardcoded conditions). In edit mode a placeholder stands in instead.
    private func sectionHasContent(_ id: String) -> Bool {
        switch id {
        case WidgetType.bacCurve.rawValue:     return session.bacCurve.count > 1
        case WidgetType.favStrip.rawValue:     return !favourites.isEmpty
        case WidgetType.drinkHistory.rawValue: return !session.drinks.isEmpty
        default:                               return true
        }
    }

    @ViewBuilder
    private func sectionView(for id: String) -> some View {
        if widgetEditMode {
            editableSection(id: id)
        } else if isSectionActive(id) && sectionHasContent(id) {
            sectionContent(id)
        }
    }

    @ViewBuilder
    private func sectionContent(_ id: String) -> some View {
        switch id {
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
                    // Honor the user's remembered serving size for this drink.
                    let drink = Drink.from(
                        template: template,
                        volume: ServingSizeMemory.volume(for: template.id))
                    session.addDrink(drink)
                    pingCity(drink)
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

    private func sectionPlaceholder(_ id: String) -> some View {
        let type = WidgetType(rawValue: id)
        return HStack(spacing: 12) {
            Image(systemName: type?.symbolName ?? "square.grid.2x2.fill")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.appTextDim)
                .frame(width: 30, height: 30)
                .background(Color.appBackground)
                .clipShape(RoundedRectangle(cornerRadius: 9))
            Text(id == Self.gridSectionID ? "Info-Kacheln" : (type?.localizedName ?? id))
                .font(.appBody)
                .foregroundStyle(Color.appTextDim)
            Spacer()
            Text("Noch keine Daten")
                .font(.appMicro)
                .foregroundStyle(Color.appTextMuted)
        }
        .padding(14)
        .homeCard(14)
        .padding(.horizontal, 16)
        .padding(.top, 16)
    }

    @ViewBuilder
    private func editableSection(id: String) -> some View {
        Group {
            if sectionHasContent(id) {
                sectionContent(id)
            } else {
                sectionPlaceholder(id)
            }
        }
        .allowsHitTesting(false)
        .opacity(isSectionActive(id) ? 1 : 0.35)
        .overlay(alignment: .topLeading) { dragHandle(id) }
        .overlay(alignment: .topTrailing) { sectionToggle(id) }
        .rotationEffect(.degrees(jiggleAngle(id)))
        .offset(y: draggingSection == id ? dragTranslation + dragCompensation : 0)
        .scaleEffect(draggingSection == id ? 1.02 : 1)
        .zIndex(draggingSection == id ? 10 : 0)
        .background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: SectionFramePreferenceKey.self,
                    value: [id: geo.frame(in: .named("homeScroll"))]
                )
            }
        )
        // The dragged section changes layout slots immediately while the other
        // sections animate out of its way. Its inverse offset keeps it locked to
        // the finger, avoiding the visible snap caused by animating both values.
        .transaction { transaction in
            if draggingSection == id { transaction.animation = nil }
        }
    }

    private func jiggleAngle(_ id: String) -> Double {
        guard widgetEditMode else { return 0 }
        if draggingSection == id { return 0 }
        let base = jiggle ? 0.7 : -0.7
        let phase = id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return phase.isMultiple(of: 2) ? base : -base
    }

    private func dragHandle(_ id: String) -> some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color.appTextDim)
            .frame(width: 30, height: 30)
            .background(Color.appCard)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color.appBorder, lineWidth: 0.5))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .padding(.leading, 2)
            .highPriorityGesture(
                DragGesture(minimumDistance: 3, coordinateSpace: .named("homeScroll"))
                    .onChanged { value in
                        if draggingSection != id {
                            draggingSection = id
                            dragSectionFrames = sectionFrames
                            dragInitialOrder = sectionOrder
                            dragCompensation = 0
                            UISelectionFeedbackGenerator().selectionChanged()
                        }
                        dragTranslation = value.translation.height
                        reorderIfNeeded(id)
                    }
                    .onEnded { value in
                        dragTranslation = value.translation.height
                        reorderIfNeeded(id)
                        withAnimation(.snappy(duration: 0.3)) {
                            draggingSection = nil
                            dragTranslation = 0
                            dragCompensation = 0
                        }
                        dragSectionFrames = [:]
                        dragInitialOrder = []
                        persistWidgetOrder()
                    }
            )
    }

    private func sectionToggle(_ id: String) -> some View {
        Button { toggleSection(id) } label: {
            Image(systemName: isSectionActive(id) ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(isSectionActive(id) ? Color.appAccent : Color.appTextDim)
                .background(Circle().fill(Color.appBackground).padding(3))
        }
        .buttonStyle(.plain)
        .padding(.trailing, 8)
        .padding(.top, 4)
    }

    private func toggleSection(_ id: String) {
        guard let profile else { return }
        var list = profile.activeWidgets
        if id == Self.gridSectionID {
            if Self.gridTiles.contains(where: { list.contains($0) }) {
                list.removeAll { Self.gridTiles.contains($0) }
            } else {
                list.append(contentsOf: Self.gridTiles)
            }
        } else if let type = WidgetType(rawValue: id) {
            if let idx = list.firstIndex(of: type) {
                list.remove(at: idx)
            } else {
                list.append(type)
            }
        }
        profile.activeWidgets = list
        modelContext.saveLogged()
    }

    private func reorderIfNeeded(_ id: String) {
        let initialOrder = dragInitialOrder.isEmpty ? sectionOrder : dragInitialOrder
        let frames = dragSectionFrames.isEmpty ? sectionFrames : dragSectionFrames
        guard initialOrder.contains(id),
              let originFrame = frames[id],
              originFrame.height > 0
        else { return }

        // Frames are frozen at drag start, so a fast movement can cross any
        // number of sections without depending on in-flight layout animation.
        guard initialOrder.allSatisfy({ frames[$0] != nil }) else { return }
        let fingerMidY = originFrame.midY + dragTranslation
        let remainingOrder = initialOrder.filter { $0 != id }
        let targetIndex = remainingOrder.reduce(into: 0) { insertionIndex, sectionID in
            if let frame = frames[sectionID], fingerMidY > frame.midY {
                insertionIndex += 1
            }
        }

        var reordered = remainingOrder
        reordered.insert(id, at: targetIndex)

        // Widgets have very different heights. Calculate the dragged widget's
        // real center in its new VStack slot instead of borrowing another
        // widget's midpoint, then invert that layout movement.
        let stackTop = initialOrder.compactMap { frames[$0]?.minY }.min() ?? originFrame.minY
        let precedingHeight = reordered.prefix(targetIndex).reduce(CGFloat.zero) { total, sectionID in
            total + (frames[sectionID]?.height ?? 0)
        }
        let targetLayoutMidY = stackTop + precedingHeight + originFrame.height / 2
        dragCompensation = originFrame.midY - targetLayoutMidY

        guard reordered != sectionOrder else { return }
        withAnimation(.snappy(duration: 0.2)) {
            sectionOrder = reordered
        }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func resolvedSectionOrder() -> [String] {
        let stored = profile?.homeSectionOrder ?? []
        var order = stored.filter { Self.defaultSectionOrder.contains($0) }
        for id in Self.defaultSectionOrder where !order.contains(id) { order.append(id) }
        return order
    }

    private func enterWidgetEdit() {
        sectionOrder = resolvedSectionOrder()
        withAnimation(.snappy(duration: 0.3)) { widgetEditMode = true }
        withAnimation(.easeInOut(duration: 0.14).repeatForever(autoreverses: true)) { jiggle = true }
    }

    private func exitWidgetEdit() {
        withAnimation(.easeInOut(duration: 0.15)) { jiggle = false }
        withAnimation(.snappy(duration: 0.3)) { widgetEditMode = false }
        persistWidgetOrder()
    }

    private func persistWidgetEditIfNeeded() {
        guard widgetEditMode else { return }
        widgetEditMode = false
        jiggle = false
        draggingSection = nil
        dragSectionFrames = [:]
        dragInitialOrder = []
        dragTranslation = 0
        dragCompensation = 0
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
