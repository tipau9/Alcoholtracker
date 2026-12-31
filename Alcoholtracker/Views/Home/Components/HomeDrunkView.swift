import SwiftUI
import SwiftData
import Charts
import UIKit

// Split out of HomeView.swift unchanged; only `private` on the top-level
// types was dropped so the files can see each other.

// MARK: - Drunk Mode Home

// Oversized, low-complexity layout shown automatically above the careful
// threshold. Important actions stay visible; secondary features open in focused
// large-format sheets instead of disappearing entirely.
struct DrunkHomeView: View {
    let session: SessionViewModel
    let profile: UserProfile?
    @Binding var showAddDrink: Bool
    let onExit: () -> Void

    // Live water count so the big "+Wasser" button gives immediate feedback.
    @State private var waterGlasses: Int = WaterLog.glassesToday()
    @State private var activePanel: DrunkHomePanel?
    @State private var heldSaveFailure = false

    private var skin: StatusSkin { profile?.statusSkin ?? .standard }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("EINFACHE ANSICHT")
                            .font(.appMicro)
                            .foregroundStyle(Color.appAccent)
                        Text("Alles Wichtige auf einen Blick")
                            .font(.appCaption)
                            .foregroundStyle(Color.appTextDim)
                    }
                    Spacer()
                    Button(action: onExit) {
                        HStack(spacing: 6) {
                            Image(systemName: "rectangle.expand.diagonal")
                            Text("Normal")
                        }
                        .font(.appCaptionBold)
                        .foregroundStyle(Color.appTextMuted)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(Color.appCard)
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(Color.appBorder, lineWidth: 0.5))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .lastTextBaseline, spacing: 5) {
                            Text(session.currentBAC.bacFormatted)
                                .font(.system(size: 112, weight: .ultraLight, design: .serif))
                                .foregroundStyle(session.bacStatus.color)
                                .monospacedDigit()
                                .minimumScaleFactor(0.72)
                                .lineLimit(1)
                            Text("‰")
                                .font(.system(size: 32, weight: .ultraLight, design: .serif))
                                .foregroundStyle(Color.appTextDim)
                        }
                        StatusPill(status: session.bacStatus, skin: skin)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(spacing: 10) {
                        DrunkQuickButton(
                            icon: "list.bullet",
                            title: "Drinks",
                            // Alcoholic only, like every other drink count in the app.
                            badge: "\(session.drinks.filter { $0.abv > 0 }.count)",
                            color: Color.appAccent
                        ) { activePanel = .drinks }

                        DrunkQuickButton(
                            icon: "arrow.up.heart.fill",
                            title: "Übergeben",
                            badge: session.vomitEvents.isEmpty ? nil : "\(session.vomitEvents.count)",
                            color: Color.statusOrange
                        ) { activePanel = .vomit }

                        DrunkQuickButton(
                            icon: "square.grid.2x2.fill",
                            title: "Mehr",
                            badge: nil,
                            color: Color.appTextDim
                        ) { activePanel = .more }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 22)

                if let soberCountdown = session.drunkModeSoberCountdown {
                    Text(soberCountdown)
                        .font(.appBodyBold)
                        .foregroundStyle(Color.appTextDim)
                        .monospacedDigit()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                }

                VStack(spacing: 14) {
                    // Hydration and logging remain the two largest direct actions.
                    Button {
                        WaterLog.addGlassToday()
                        withAnimation(.easeInOut(duration: 0.2)) { waterGlasses = WaterLog.glassesToday() }
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "drop.fill")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Wasser trinken")
                                Text("Heute \(waterGlasses) \(waterGlasses == 1 ? "Glas" : "Gläser")")
                                    .font(.appCaption)
                                    .opacity(0.72)
                            }
                            Spacer()
                            Image(systemName: "plus.circle.fill")
                        }
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.statusGreen)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 18)
                        .background(Color.statusGreen.opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color.statusGreen.opacity(0.4), lineWidth: 1))
                    }
                    .buttonStyle(.pressable)

                    Button { showAddDrink = true } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus.circle.fill")
                            Text("Drink hinzufügen")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Color.appBackground)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 22)
                        .background(Color.appAccent)
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                    }
                    .buttonStyle(.pressable)
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 110)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { waterGlasses = WaterLog.glassesToday() }
        .onReceive(NotificationCenter.default.publisher(for: WaterLog.didChange)) { _ in
            waterGlasses = WaterLog.glassesToday()
        }
        .sheet(item: $activePanel, onDismiss: releaseSaveFailure) { panel in
            switch panel {
            case .drinks:
                DrunkDrinksPanel(
                    session: session,
                    profile: profile,
                    onAdd: { openAddDrinkAfterClosingPanel() },
                    onSaveAttempt: holdSaveFailure
                )
            case .vomit:
                DrunkVomitPanel(session: session)
            case .more:
                DrunkMorePanel(session: session, profile: profile, onNormalView: onExit)
            }
        }
    }

    // "Doppeln" runs inside the panel sheet, where Home's alert would be
    // dropped: park the failure and raise it again once the panel is closed.
    private func holdSaveFailure() {
        guard session.saveFailed else { return }
        session.saveFailed = false
        heldSaveFailure = true
    }

    private func releaseSaveFailure() {
        guard heldSaveFailure else { return }
        heldSaveFailure = false
        session.saveFailed = true
    }

    private func openAddDrinkAfterClosingPanel() {
        activePanel = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            showAddDrink = true
        }
    }
}

enum DrunkHomePanel: String, Identifiable {
    case drinks, vomit, more
    var id: String { rawValue }
}

struct DrunkQuickButton: View {
    let icon: String
    let title: String
    let badge: String?
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: icon)
                        .font(.system(size: 21, weight: .semibold))
                        .frame(width: 30, height: 26)
                    if let badge {
                        Text(badge)
                            .scaledFont(size: 9, weight: .black, design: .rounded)
                            .foregroundStyle(Color.appBackground)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 17, minHeight: 17)
                            .background(color)
                            .clipShape(Capsule())
                            .offset(x: 9, y: -7)
                    }
                }
                Text(title)
                    .scaledFont(size: 10, weight: .bold)
                    .lineLimit(1)
            }
            .foregroundStyle(color)
            .frame(width: 76, height: 58)
            .background(color.opacity(0.11))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(color.opacity(0.30), lineWidth: 0.8))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(badge.map { "\(title), \($0)" } ?? title)
    }
}

struct DrunkPanelHeader: View {
    let icon: String
    let title: String
    let subtitle: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color.appAccent)
                .frame(width: 48, height: 48)
                .background(Color.appAccent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 15))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .scaledFont(size: 24, weight: .bold)
                    .foregroundStyle(Color.appText)
                Text(subtitle)
                    .font(.appCaption)
                    .foregroundStyle(Color.appTextDim)
            }
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.appTextDim)
                    .frame(width: 42, height: 42)
                    .background(Color.appCard)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }
}

struct DrunkDrinksPanel: View {
    let session: SessionViewModel
    let profile: UserProfile?
    let onAdd: () -> Void
    let onSaveAttempt: () -> Void

    @State private var editingDrink: Drink?

    // Same wording as the Home list header: water and soft drinks are listed
    // but not counted as drinks.
    private var drinkCountText: String {
        let count = session.drinks.filter { $0.abv > 0 }.count
        let soft = session.drinks.count - count
        return "\(count) Drink\(count == 1 ? "" : "s")\(soft > 0 ? ", \(soft) alkoholfrei" : "")"
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    DrunkPanelHeader(
                        icon: "list.bullet",
                        title: "Deine Getränke",
                        subtitle: drinkCountText
                    )

                    if session.drinks.isEmpty {
                        ContentUnavailableView(
                            "Noch keine Getränke",
                            systemImage: "mug",
                            description: Text("Füge deinen ersten Drink hinzu.")
                        )
                        .foregroundStyle(Color.appTextDim)
                        .padding(.vertical, 44)
                    } else {
                        ForEach(Array(session.drinks.reversed())) { drink in
                            DrunkDrinkManageCard(
                                drink: drink,
                                onEdit: { editingDrink = drink },
                                onDuplicate: {
                                    session.duplicateDrink(drink)
                                    onSaveAttempt()
                                },
                                onFinish: { session.finishDrinkNow(drink) }
                            )
                        }
                    }

                    PrimaryButton(title: "Drink hinzufügen", icon: "plus", action: onAdd)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 36)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .sheet(item: $editingDrink) { drink in
            DrinkEditSheet(
                drink: drink,
                profile: profile,
                onSave: { volume, timestamp, duration in
                    session.updateDrink(
                        drink,
                        volume: volume,
                        timestamp: timestamp,
                        durationMinutes: duration
                    )
                },
                onDelete: { session.removeDrink(drink, recordUndo: true) }
            )
        }
    }
}

struct DrunkDrinkManageCard: View {
    let drink: Drink
    let onEdit: () -> Void
    let onDuplicate: () -> Void
    let onFinish: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                DrinkIconView(drink: drink, size: 22)
                    .frame(width: 50, height: 50)
                    .background(Color.appAccent.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                VStack(alignment: .leading, spacing: 3) {
                    Text(drink.name)
                        .font(.appBodyBold)
                        .foregroundStyle(Color.appText)
                        .lineLimit(1)
                    Text("\(Int(drink.volume)) ml · \(String(format: "%.1f", locale: germanLocale, drink.abv)) % · \(drink.timestamp.formatted(.dateTime.hour().minute(.twoDigits)))")
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                Spacer()
            }

            HStack(spacing: 10) {
                DrunkDrinkAction(icon: "pencil", title: "Bearbeiten", color: Color.appAccent, action: onEdit)
                DrunkDrinkAction(icon: "plus.square.on.square", title: "Doppeln", color: Color.appTextDim, action: onDuplicate)
                DrunkDrinkAction(icon: "checkmark.circle.fill", title: "Fertig", color: Color.statusGreen, action: onFinish)
            }
        }
        .padding(16)
        .homeCard(20, lineWidth: 0.6)
    }
}

struct DrunkDrinkAction: View {
    let icon: String
    let title: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                Text(title)
                    .scaledFont(size: 10, weight: .bold)
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(color.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 13))
        }
        .buttonStyle(.pressable)
    }
}

struct DrunkVomitPanel: View {
    let session: SessionViewModel
    @State private var showConfirmation = false

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            VStack(spacing: 24) {
                DrunkPanelHeader(
                    icon: "arrow.up.heart.fill",
                    title: "Übergeben",
                    subtitle: "Einfach und sicher protokollieren"
                )

                Spacer()

                Image(systemName: "arrow.up.heart.fill")
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundStyle(Color.statusOrange)
                    .frame(width: 112, height: 112)
                    .background(Color.statusOrange.opacity(0.13))
                    .clipShape(Circle())

                VStack(spacing: 8) {
                    Text(session.vomitEvents.isEmpty
                         ? "Noch nicht protokolliert"
                         : "Heute \(session.vomitEvents.count)× protokolliert")
                        .font(.system(size: 25, weight: .bold))
                        .foregroundStyle(Color.appText)
                    Text("Es wird nur noch nicht aufgenommener Alkohol berücksichtigt. Der aktuelle Blutalkoholwert fällt dadurch nicht sofort.")
                        .font(.appBody)
                        .foregroundStyle(Color.appTextDim)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Button { showConfirmation = true } label: {
                    Label("Jetzt Übergeben protokollieren", systemImage: "plus.circle.fill")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(Color.appBackground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                        .background(Color.statusOrange)
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                }
                .buttonStyle(.pressable)

                if !session.vomitEvents.isEmpty {
                    Button { session.removeLastVomit() } label: {
                        Label("Letzten Eintrag rückgängig", systemImage: "arrow.uturn.backward")
                            .font(.appBodyBold)
                            .foregroundStyle(Color.appTextDim)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.appCard)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 32)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .confirmationDialog("Übergeben jetzt protokollieren?", isPresented: $showConfirmation, titleVisibility: .visible) {
            Button("Protokollieren") { session.logVomit() }
            Button("Abbrechen", role: .cancel) {}
        }
    }
}

struct DrunkMorePanel: View {
    let session: SessionViewModel
    let profile: UserProfile?
    let onNormalView: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var driveReadyText: String {
        guard session.currentBAC > session.drivingLimit + 0.005 else { return "Unter Grenzwert" }
        guard let hours = session.hoursUntil(session.drivingLimit) else { return "> 72 h" }
        return hours.asHoursMinutes
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    DrunkPanelHeader(
                        icon: "square.grid.2x2.fill",
                        title: "Mehr Funktionen",
                        subtitle: "Groß, klar und direkt erreichbar"
                    )

                    HStack(spacing: 12) {
                        DrunkStatTile(icon: "car.fill", value: driveReadyText, label: "Fahrbereit", color: Color.statusOrange)
                        DrunkStatTile(icon: "flame.fill", value: "\(session.totalCalories)", label: "kcal", color: Color.appAccent)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("MAGENSTATUS")
                            .font(.appCaptionBold)
                            .foregroundStyle(Color.appTextDim)
                        StomachChipRow(session: session, spacing: 10)
                    }

                    MealActionCard(session: session)
                    BreathalyzerCard(session: session)

                    SafetyActionsCard(profile: profile)

                    Button {
                        dismiss()
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(250))
                            onNormalView()
                        }
                    } label: {
                        Label("Alle Details in normaler Ansicht", systemImage: "rectangle.expand.diagonal")
                            .font(.appBodyBold)
                            .foregroundStyle(Color.appText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 17)
                            .homeCard(18, lineWidth: 0.7)
                    }
                    .buttonStyle(.pressable)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 36)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
    }
}

struct DrunkStatTile: View {
    let icon: String
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(color)
            Text(value)
                .scaledFont(size: 22, weight: .bold, design: .rounded)
                .foregroundStyle(Color.appText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.appCaption)
                .foregroundStyle(Color.appTextDim)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(color.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(color.opacity(0.25), lineWidth: 0.7))
    }
}
