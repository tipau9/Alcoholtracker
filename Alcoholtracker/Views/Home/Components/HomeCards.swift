import SwiftUI
import SwiftData
import Charts
import UIKit

// Split out of HomeView.swift unchanged; only `private` on the top-level
// types was dropped so the files can see each other.

// MARK: - Achievement Unlock Toast

struct AchievementUnlockToast: View {
    let achievement: Achievement
    let count: Int
    let onDismiss: () -> Void

    var body: some View {
        Button(action: onDismiss) {
            HStack(spacing: 12) {
                Image(systemName: achievement.icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.appAccent)
                    .frame(width: 40, height: 40)
                    .background(Color.appAccent.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 11))

                VStack(alignment: .leading, spacing: 2) {
                    Text(count > 1 ? "\(count) neue Achievements" : "Achievement freigeschaltet")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextDim)
                    Text(count > 1 ? "\(achievement.title) und mehr" : achievement.title)
                        .font(.appCaptionBold)
                        .foregroundStyle(Color.appText)
                }

                Spacer()

                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.appTextDim)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .glassCard(cornerRadius: 16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.appAccent.opacity(0.3), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.3), radius: 12, y: 4)
        }
        .buttonStyle(.pressable)
        .padding(.horizontal, 20)
    }
}

// MARK: - Pacing hint

struct PacingHintBanner: View {
    let message: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "drop.fill")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.statusOrange)
                .frame(width: 36, height: 36)
                .background(Color.statusOrange.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                Text("Trink-Tempo")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
                Text(message)
                    .font(.appCaptionBold)
                    .foregroundStyle(Color.appText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glassCard(cornerRadius: 16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.statusOrange.opacity(0.4), lineWidth: 0.5)
        )
    }
}

// MARK: - Weekly limit card

struct WeeklyLimitCard: View {
    let used: Int
    let limit: Int

    private var fraction: Double {
        guard limit > 0 else { return 0 }
        return min(Double(used) / Double(limit), 1.0)
    }

    private var tint: Color {
        if used >= limit { return Color.statusRed }
        if used >= limit - 2 { return Color.statusOrange }
        return Color.appAccent
    }

    private var caption: String {
        if used >= limit { return "Wochenlimit erreicht" }
        if used >= limit - 2 { return "Wochenlimit fast erreicht" }
        return "Diese Woche"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(caption)
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
                Spacer()
                Text("\(used)/\(limit) Drinks")
                    .font(.appCaptionBold)
                    .foregroundStyle(tint)
                    .monospacedDigit()
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.appBorder.opacity(0.4))
                    Capsule()
                        .fill(tint)
                        .frame(width: max(6, geo.size.width * fraction))
                }
            }
            .frame(height: 8)
            .animation(.appGentle, value: fraction)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .homeCard(16)
    }
}

// MARK: - Milestone Card (Fahrbereit-Countdown)

struct MilestoneCard: View {
    let session: SessionViewModel
    let profile: UserProfile?

    private var isProbation: Bool { profile?.isProbationaryDriver ?? false }
    // The legal limit the label names, not the adjustable warning threshold. In
    // Probezeit the same epsilon as UserProfile.mayDrive absorbs a residual 0,00x.
    private var target: Double { isProbation ? 0.005 : 0.5 }

    var body: some View {
        // Re-evaluates every minute so the countdown and target time stay fresh
        // without the parent view having to tick.
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let hours = session.hoursUntil(target)
            HStack(spacing: 14) {
                Image(systemName: "car.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.appAccent)
                    .frame(width: 34, height: 34)
                    .background(Color.appAccent.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 3) {
                    Text(isProbation ? "Unter 0,0 ‰" : "Unter 0,5 ‰")
                        .font(.appCaptionBold)
                        .foregroundStyle(Color.appText)
                    Text(subtitle(hours: hours, now: context.date))
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextDim)
                }

                Spacer(minLength: 8)

                countdownPill(hours: hours)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .homeCard(16)
        }
    }

    private func subtitle(hours: Double?, now: Date) -> String {
        guard let h = hours else { return "Mehr als 24 Stunden" }
        guard h > 0 else { return "Du bist unter dem Limit" }
        let eta = now.addingTimeInterval(h * 3600)
        return "um \(eta.formatted(date: .omitted, time: .shortened)) Uhr"
    }

    private func countdownLabel(hours: Double?) -> (text: String, color: Color) {
        guard let h = hours else { return ("> 72 h", Color.statusOrange) }
        guard h > 0 else { return ("Jetzt", Color.statusGreen) }
        let totalMinutes = Int((h * 60).rounded())
        if totalMinutes < 60 { return ("in \(totalMinutes) min", Color.appAccent) }
        return ("in \(totalMinutes / 60) h \(totalMinutes % 60) min", Color.appAccent)
    }

    private func countdownPill(hours: Double?) -> some View {
        let (text, color) = countdownLabel(hours: hours)
        return Text(text)
            .font(.appCaptionBold)
            .monospacedDigit()
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }
}

// MARK: - Day Stats Card

struct DayStatsCard: View {
    let session: SessionViewModel

    // Memoised: bacCurve24h runs a full BAC integration, so it must never be
    // computed in body. Refreshed only when the BAC actually changes.
    @State private var maxToday: Double = 0

    private var todayDrinks: [Drink] {
        let cal = Calendar.current
        let today = cal.logicalDay(for: Date())
        // Alcoholic only: a water or soft drink is not a "Drink" here.
        return session.drinks.filter { $0.abv > 0 && cal.logicalDay(for: $0.timestamp) == today }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "HEUTE")

            HStack(spacing: 0) {
                statBlock(value: "\(todayDrinks.count)", unit: nil, label: "Drinks")
                blockDivider
                statBlock(value: String(format: "%.2f", locale: germanLocale, maxToday), unit: "‰", label: "Maximum")
                blockDivider
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    statBlock(value: sinceLastText(now: context.date), unit: nil, label: "Letzter Drink")
                }
            }
            .padding(.vertical, 16)
            .homeCard(16)
        }
        .task { refreshMax() }
        .onChange(of: session.currentBAC) { _, _ in refreshMax() }
    }

    private func refreshMax() {
        let now = Date()
        // Tonight, not the calendar day: from the logical day's 06:00 start, or
        // earlier when the session still carries last night's drinks.
        let from = min(Calendar.current.logicalDayStart(for: now),
                       session.drinks.map(\.timestamp).min() ?? now)
        let peak = session.bacCurve24h
            .filter { $0.date <= now && $0.date >= from }
            .map(\.bac)
            .max() ?? 0
        maxToday = max(peak, session.currentBAC)
    }

    private func sinceLastText(now: Date) -> String {
        guard let last = session.drinks.filter({ $0.abv > 0 }).map(\.timestamp).max() else { return "-" }
        let minutes = max(0, Int(now.timeIntervalSince(last) / 60))
        if minutes < 60 { return "\(minutes) min" }
        return String(format: "%d:%02d h", minutes / 60, minutes % 60)
    }

    private func statBlock(value: String, unit: String?, label: String) -> some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appText)
                    .monospacedDigit()
                if let unit {
                    Text(unit)
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                }
            }
            Text(label)
                .font(.appMicro)
                .foregroundStyle(Color.appTextDim)
        }
        .frame(maxWidth: .infinity)
    }

    private var blockDivider: some View {
        Rectangle()
            .fill(Color.appBorder)
            .frame(width: 0.5, height: 32)
    }
}

// MARK: - Safety Actions Card

struct SafetyActionsCard: View {
    let profile: UserProfile?

    @Environment(SupabaseService.self) private var supabase
    @Environment(LocationService.self) private var locationService

    @State private var showRidePicker = false
    @State private var showSOSConfirm = false
    @State private var sosActive = false
    @State private var sosSending = false
    @State private var sosProblem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "SICHER NACH HAUSE")

            HStack(spacing: 12) {
                Button { showRidePicker = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "car.circle.fill")
                            .font(.system(size: 16, weight: .medium))
                        Text("Fahrt rufen")
                            .font(.appCaptionBold)
                    }
                    .foregroundStyle(Color.appBackground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.appAccent)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.pressable)

                Button {
                    if supabase.isSignedIn {
                        showSOSConfirm = true
                    } else {
                        sosProblem = "SOS erreicht deine Freunde erst, wenn du angemeldet bist. Bei Gefahr ruf direkt den Notruf 112."
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 15, weight: .semibold))
                        Text(sosSending ? "Sendet..." : sosActive ? "SOS aktiv" : "SOS")
                            .font(.appCaptionBold)
                    }
                    .foregroundStyle(Color.statusRed)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.statusRed.opacity(sosActive ? 0.22 : 0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(Color.statusRed.opacity(0.5), lineWidth: 0.5)
                    )
                }
                .buttonStyle(.pressable)
                .disabled(sosSending)
            }
        }
        .task { sosActive = supabase.myProfile?.sosActive ?? false }
        .alert("SOS", isPresented: Binding(
            get: { sosProblem != nil },
            set: { if !$0 { sosProblem = nil } }
        ), presenting: sosProblem) { _ in
            Button("OK", role: .cancel) {}
        } message: { problem in
            Text(problem)
        }
        .sheet(isPresented: $showRidePicker) {
            RidePickerSheet(locationService: locationService)
        }
        .confirmationDialog(
            sosActive ? "SOS beenden?" : "SOS an deine Freunde senden?",
            isPresented: $showSOSConfirm,
            titleVisibility: .visible
        ) {
            if sosActive {
                Button("SOS beenden") { toggleSOS() }
            } else {
                Button("SOS senden", role: .destructive) { toggleSOS() }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text(sosActive
                 ? "Deine Freunde sehen dann kein SOS mehr."
                 : "Deine Freunde werden benachrichtigt, dass du Hilfe brauchst.")
        }
    }

    // "SOS aktiv" only once the server has it: showing it for a call that failed
    // would leave the user waiting for friends who were never told.
    private func toggleSOS() {
        let newState = !sosActive
        sosSending = true
        Task {
            defer { sosSending = false }
            do {
                try await supabase.setSOS(newState)
                sosActive = newState
            } catch {
                sosProblem = newState
                    ? "SOS wurde nicht gesendet, deine Freunde wissen nichts davon. Prüfe deine Verbindung und versuch es nochmal. Bei Gefahr ruf direkt den Notruf 112."
                    : "SOS konnte nicht beendet werden, deine Freunde sehen es noch. Prüfe deine Verbindung und versuch es nochmal."
            }
        }
    }
}
