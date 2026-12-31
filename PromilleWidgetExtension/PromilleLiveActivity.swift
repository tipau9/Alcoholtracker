import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Lock Screen quick-add intents
//
// Buttons embedded directly in a Live Activity need LiveActivityIntent (iOS 16.2+),
// not a plain AppIntent - that's what accessory widgets like PromilleLockScreenWidget
// use. Both funnel through the same pending-queue mechanism in SharedStateStore so the
// main app can commit them to SwiftData / WaterLog next time it's active, mirroring the
// existing "Letzten Drink nochmal" button.

struct AddWaterGlassIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Wasser hinzufügen"
    static var description = IntentDescription("Ein Glas Wasser vermerken")

    func perform() async throws -> some IntentResult {
        SharedStateStore.addPendingWaterGlass()
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// The Live Activity's drink button repeats your last drink (not everyone drinks
// beer); a 0,5 l beer only when there is none yet.
struct AddQuickBeerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Drink nochmal"
    static var description = IntentDescription("Letzten Drink erneut hinzufügen, sonst ein Bier (0,5 l)")
    // Live Activity button only; Shortcuts offers AddLastDrinkIntent ("Drink nochmal").
    static var isDiscoverable: Bool { false }

    func perform() async throws -> some IntentResult {
        if SharedStateStore.repeatLastDrink() != nil { return .result() }
        let pending = PendingWidgetDrink(
            id: UUID(),
            name: "Bier (0,5 l)",
            volume: 500,
            abv: 4.9,
            calories: 215,
            iconName: "mug.fill",
            categoryRaw: "beer",
            timestamp: Date()
        )
        SharedStateStore.appendPendingDrink(pending)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// MARK: - Lock Screen / notification banner view

struct LALockScreenView: View {
    let context: ActivityViewContext<PromilleActivityAttributes>

    private var bac: Double { laDisplayBAC(context) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 16) {

                // Left column: big BAC + status label
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top, spacing: 2) {
                        Text(laFormatBAC(bac))
                            .font(.system(size: 40, weight: .light, design: .serif))
                            .foregroundStyle(laStatusColor(bac))
                            .monospacedDigit()
                        Text("‰")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(laStatusColor(bac))
                            .padding(.top, 7)
                    }
                    Text(laStatusLabel(bac))
                        .font(.system(size: 9, weight: .semibold))
                        .tracking(1.5)
                        .foregroundStyle(laStatusColor(bac))
                    if let soberAt = context.state.soberAt, soberAt.timeIntervalSinceNow > 60 {
                        Text("nüchtern ~ \(soberAt, style: .time)")
                            .font(.system(size: 10))
                            .foregroundStyle(Color(red: 0.659, green: 0.620, blue: 0.537))
                    }
                }

                Rectangle()
                    .fill(Color(red: 0.165, green: 0.129, blue: 0.110))
                    .frame(width: 0.5)
                    .padding(.vertical, 4)

                // Right column: two countdown rows
                VStack(alignment: .leading, spacing: 12) {
                    LATimerRow(
                        icon: "checkmark.circle.fill",
                        label: "Nüchtern",
                        target: context.state.soberAt,
                        color: Color(red: 0.420, green: 0.608, blue: 0.431)
                    )
                    LATimerRow(
                        icon: "car.fill",
                        label: "Grenzwert",
                        target: context.state.driveReadyAt,
                        color: Color(red: 0.788, green: 0.502, blue: 0.184)
                    )
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Rectangle()
                .fill(Color(red: 0.165, green: 0.129, blue: 0.110))
                .frame(height: 0.5)

            HStack(spacing: 10) {
                Button(intent: AddWaterGlassIntent()) {
                    LAQuickAddLabel(icon: "waterbottle.fill", text: "+ Wasser")
                }
                .buttonStyle(.plain)

                Button(intent: AddQuickBeerIntent()) {
                    LAQuickAddLabel(icon: "arrow.counterclockwise", text: "+ \(laRepeatName)")
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
    }
}

// Name of the drink the button repeats, without the size suffix ("Bier (0,5 l)").
private var laRepeatName: String {
    guard let last = SharedStateStore.readSession().drinks.last else { return "Bier" }
    return last.name.components(separatedBy: " (").first ?? last.name
}

private struct LAQuickAddLabel: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(Color(red: 0.788, green: 0.502, blue: 0.184))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(red: 0.788, green: 0.502, blue: 0.184).opacity(0.14))
        )
    }
}

private struct LATimerRow: View {
    let icon: String
    let label: String
    let target: Date?
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 10))
                    .foregroundStyle(Color(red: 0.659, green: 0.620, blue: 0.537))
                LACountdown(target: target)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(red: 0.941, green: 0.910, blue: 0.824))
                    .monospacedDigit()
            }
        }
    }
}

// Ticks on its own: the system redraws timer text every second, so the countdown
// stays right on a locked phone between the app's updates. A fixed "2h 13m"
// string froze at whatever it was when the app last pushed.
private struct LACountdown: View {
    let target: Date?

    var body: some View {
        if let target, target.timeIntervalSinceNow > 60 {
            Text(timerInterval: Date()...target, countsDown: true)
        } else {
            Text(target == nil ? "> 24 h" : "Jetzt")
        }
    }
}

// MARK: - Live Activity widget

struct PromilleLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PromilleActivityAttributes.self) { context in
            LALockScreenView(context: context)
                .activityBackgroundTint(Color(red: 0.039, green: 0.031, blue: 0.027))
                .activitySystemActionForegroundColor(Color(red: 0.941, green: 0.910, blue: 0.824))
                .widgetURL(URL(string: "promille://open"))
        } dynamicIsland: { context in
            let bac = laDisplayBAC(context)

            return DynamicIsland {
                // Expanded: shown when user long-presses the island
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Image(systemName: "drop.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Color(red: 0.788, green: 0.502, blue: 0.184))
                            Text("promille.")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Color(red: 0.941, green: 0.910, blue: 0.824))
                        }
                        HStack(alignment: .top, spacing: 2) {
                            Text(laFormatBAC(bac))
                                .font(.system(size: 34, weight: .light, design: .serif))
                                .foregroundStyle(laStatusColor(bac))
                                .monospacedDigit()
                            Text("‰")
                                .font(.system(size: 12))
                                .foregroundStyle(laStatusColor(bac))
                                .padding(.top, 5)
                        }
                    }
                    .padding(.leading, 4)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 6) {
                        Text(laStatusLabel(bac))
                            .font(.system(size: 9, weight: .semibold))
                            .tracking(1)
                            .foregroundStyle(laStatusColor(bac))
                        Text("\(context.state.drinkCount) Drinks")
                            .font(.system(size: 11))
                            .foregroundStyle(Color(red: 0.659, green: 0.620, blue: 0.537))
                    }
                    .padding(.trailing, 4)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 28) {
                        LAExpandedTimer(
                            icon: "checkmark.circle.fill",
                            label: "Nüchtern",
                            target: context.state.soberAt,
                            color: Color(red: 0.420, green: 0.608, blue: 0.431)
                        )
                        LAExpandedTimer(
                            icon: "car.fill",
                            label: "Grenzwert",
                            target: context.state.driveReadyAt,
                            color: Color(red: 0.788, green: 0.502, blue: 0.184)
                        )
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 4)
                }

            } compactLeading: {
                // Drop icon removed: BAC number + "‰" split across leading/trailing
                // is already tight on compact island — icon caused overflow under notch.
                Text(laFormatBAC(bac))
                    .font(.system(size: 14, weight: .semibold, design: .serif))
                    .foregroundStyle(laStatusColor(bac))
                    .monospacedDigit()
                    .padding(.leading, 2)

            } compactTrailing: {
                Text("‰")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(laStatusColor(bac))

            } minimal: {
                Text(laFormatBACShort(bac))
                    .font(.system(size: 13, weight: .semibold, design: .serif))
                    .foregroundStyle(laStatusColor(bac))
                    .monospacedDigit()
            }
            .widgetURL(URL(string: "promille://open"))
            .keylineTint(laStatusColor(bac))
        }
    }
}

private struct LAExpandedTimer: View {
    let icon: String
    let label: String
    let target: Date?
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 9))
                    .foregroundStyle(Color(red: 0.659, green: 0.620, blue: 0.537))
                LACountdown(target: target)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(red: 0.941, green: 0.910, blue: 0.824))
                    .monospacedDigit()
            }
        }
    }
}

// MARK: - File-local helpers (mirrors PromilleWidget.swift without private)

// The pushed number until the stale date (the sober time). Past it the app has
// not updated for hours, so read the curve it wrote instead of the old snapshot.
private func laDisplayBAC(_ context: ActivityViewContext<PromilleActivityAttributes>) -> Double {
    guard context.isStale else { return context.state.bac }
    return SharedStateStore.curveBAC(at: Date(), eliminationRate: context.state.eliminationRate) ?? 0
}

// Thresholds and labels follow the user's settings and status skin, like the
// widget and the app (SharedStatusConfig), instead of fixed 0,3 / 0,8 values.
private func laStatusColor(_ bac: Double) -> Color {
    let config = SharedStateStore.readStatusConfig()
    switch bac {
    case ..<config.tipsyThreshold:   return Color(red: 0.420, green: 0.608, blue: 0.431)
    case ..<config.drunkThreshold:   return Color(red: 0.898, green: 0.757, blue: 0.345)
    case ..<config.carefulThreshold: return Color(red: 0.898, green: 0.627, blue: 0.333)
    default:                         return Color(red: 0.898, green: 0.314, blue: 0.314)
    }
}

private func laStatusLabel(_ bac: Double) -> String {
    SharedStateStore.readStatusConfig().label(forBAC: bac).uppercased(with: Locale(identifier: "de_DE"))
}

private func laFormatBAC(_ value: Double) -> String {
    String(format: "%.2f", locale: Locale(identifier: "de_DE"), value)
}

private func laFormatBACShort(_ value: Double) -> String {
    if value < 0.01 { return "0,0" }
    return String(format: "%.1f", locale: Locale(identifier: "de_DE"), value)
}
