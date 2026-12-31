import SwiftUI
import SwiftData
import Charts
import UIKit

// Split out of HomeView.swift unchanged; only `private` on the top-level
// types was dropped so the files can see each other.

// MARK: - Widget Grid

struct HomeWidgetGrid: View {
    let session: SessionViewModel
    let active: [WidgetType]
    // Heat-driven sweat loss (ml) added to the water deficit (Wetter-Korrelation).
    var extraSweatML: Double = 0
    // WaterLog lives in UserDefaults, which SwiftUI does not observe.
    @State private var waterTick = 0

    // Label reflects the user's actual legal limit (0,0 ‰ in der Probezeit).
    private var limitLabel: String {
        let s = String(format: "%.1f", locale: germanLocale, session.drivingLimit)
        return "Bis \(s) ‰"
    }

    private var untilLimitText: String {
        let limit = session.drivingLimit
        guard session.currentBAC > limit + 0.005 else {
            return session.currentBAC > 0.01 ? "Unter Grenzwert" : "Nüchtern"
        }
        guard let h = session.hoursUntil(limit) else { return "> 72 h" }
        return h <= 0 ? "Unter Grenzwert" : h.asHoursMinutes
    }

    private var waterText: String {
        // Exact compensation: grosses the deficit up for ADH pass-through, credits
        // water already logged today, and adds warm-weather sweat loss, so the tile
        // reflects what is still needed rather than the raw shortfall.
        _ = waterTick // re-read when a glass is logged anywhere
        let loggedML = Double(WaterLog.glassesToday()) * WaterLog.glassML
        let glasses = HydrationCalculator.compensationGlasses(
            for: session.drinks, extraNetML: loggedML - extraSweatML)
        if glasses == 0 { return "Ausreichend" }
        return "\(glasses) \(glasses == 1 ? "Glas" : "Gläser")"
    }

    private var isOverLimit: Bool { session.currentBAC > session.drivingLimit + 0.005 }

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
            spacing: 12
        ) {
            if active.contains(.timeToLimit) {
                InfoWidget(
                    icon: "car.fill",
                    label: limitLabel,
                    value: untilLimitText,
                    iconColor: isOverLimit ? Color.statusOrange : Color.appAccent,
                    isHighlighted: isOverLimit
                )
            }

            if active.contains(.water) {
                InfoWidget(
                    icon: "drop.fill",
                    label: "Wasser",
                    value: waterText,
                    iconColor: Color.appAccent
                )
            }

            if active.contains(.calories) {
                InfoWidget(
                    icon: "flame.fill",
                    label: "Kalorien",
                    value: session.totalCalories == 0 ? "0 kcal" : "\(session.totalCalories) kcal",
                    iconColor: Color.statusOrange
                )
            }

            if active.contains(.drinkCount) {
                InfoWidget(
                    icon: "figure.walk",
                    label: "Drinks heute",
                    value: "\(session.drinks.filter { $0.abv > 0 }.count)",
                    iconColor: Color.statusGreen
                )
            }

            if active.contains(.hangover) {
                let level = session.hangoverForecast
                InfoWidget(
                    icon: level.symbolName,
                    label: HangoverLog.isAdapted(HangoverLog.correction()) ? "Kater-Prognose, angepasst" : "Kater-Prognose",
                    value: level.label,
                    iconColor: level.color
                )
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: WaterLog.didChange)) { _ in waterTick += 1 }
    }
}

// MARK: - Favourites Strip

struct FavouritesStrip: View {
    let templates: [DrinkTemplate]
    let onAdd: (DrinkTemplate) -> Void
    let onLongPress: (DrinkTemplate) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "SCHNELL HINZUFÜGEN")
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(templates) { template in
                        FavChip(
                            template: template,
                            onTap: { onAdd(template) },
                            onLongPress: { onLongPress(template) }
                        )
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }
}

struct FavChip: View {
    let template: DrinkTemplate
    let onTap: () -> Void
    let onLongPress: () -> Void

    // Each tap bumps the trigger: haptic tick plus a small "+1" flying up.
    @State private var addTrigger = 0

    var body: some View {
        HStack(spacing: 6) {
            DrinkIconView(template: template, size: 12)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.appAccent)
            Text(template.name)
                .font(.appCaption)
                .foregroundStyle(Color.appText)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Color.appCard)
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(Color.appBorder, lineWidth: 0.5))
        .overlay(alignment: .top) {
            FlyUpPlusOne(trigger: addTrigger)
        }
        .contentShape(Capsule())
        .onTapGesture {
            addTrigger += 1
            onTap()
        }
        .onLongPressGesture(minimumDuration: 0.5, perform: { onLongPress() })
        .sensoryFeedback(.impact(weight: .light), trigger: addTrigger)
    }
}

// Small "+1" that rises out of the tapped chip and fades. Restarts cleanly on
// rapid taps because the trigger resets the state before each run.
struct FlyUpPlusOne: View {
    let trigger: Int
    @State private var animating = false

    var body: some View {
        Text("+1")
            .font(.appCaptionBold)
            .foregroundStyle(Color.appAccent)
            .opacity(trigger > 0 && !animating ? 1 : 0)
            .offset(y: animating ? -30 : -6)
            .allowsHitTesting(false)
            .onChange(of: trigger) { _, _ in
                animating = false
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 30_000_000)
                    withAnimation(AppTheme.shared.reducedMotion ? nil : .easeOut(duration: 0.7)) { animating = true }
                }
            }
    }
}
