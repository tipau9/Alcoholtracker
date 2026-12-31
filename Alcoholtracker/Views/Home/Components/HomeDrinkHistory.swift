import SwiftUI
import SwiftData
import Charts
import UIKit

// Split out of HomeView.swift unchanged; only `private` on the top-level
// types was dropped so the files can see each other.

// MARK: - Drink History Section

struct DrinkHistorySection: View {
    let session: SessionViewModel
    let onEdit: (Drink) -> Void
    @State private var showsAllDrinks = false

    private var recent: [Drink] {
        let newestFirst = session.drinks.reversed()
        return showsAllDrinks
            ? Array(newestFirst)
            : Array(newestFirst.prefix(4))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                // "HEUTE" is the day stats card above.
                SectionLabel(text: "EINGETRAGEN")
                Spacer()
                // Water and soft drinks are listed but not counted as drinks.
                let count = session.drinks.filter { $0.abv > 0 }.count
                let soft = session.drinks.count - count
                Text("\(count) Drink\(count == 1 ? "" : "s")\(soft > 0 ? ", \(soft) alkoholfrei" : "")")
                    .font(.appCaption)
                    .foregroundStyle(Color.appTextDim)
            }

            ForEach(recent) { drink in
                DrinkRowView(
                    drink: drink,
                    stomachStatus: session.stomachStatus,
                    onDelete: { session.removeDrink(drink, recordUndo: true) },
                    onDuplicate: { session.duplicateDrink(drink) },
                    onFinish: { session.finishDrinkNow(drink) },
                    onEdit: { onEdit(drink) }
                )
            }

            if session.drinks.count > 4 {
                Button {
                    withAnimation(.snappy(duration: 0.28)) {
                        showsAllDrinks.toggle()
                    }
                } label: {
                    HStack(spacing: 7) {
                        Text(showsAllDrinks
                             ? "Weniger anzeigen"
                             : "Noch \(session.drinks.count - 4) anzeigen")
                        Image(systemName: showsAllDrinks ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .font(.appCaptionBold)
                    .foregroundStyle(Color.appAccent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Color.appAccent.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.appAccent.opacity(0.18), lineWidth: 0.5)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showsAllDrinks
                                    ? "Weniger Drinks anzeigen"
                                    : "Alle Drinks von heute anzeigen")
            }
        }
    }
}

struct DrinkRowView: View {
    let drink: Drink
    let stomachStatus: StomachStatus
    let onDelete: () -> Void
    let onDuplicate: () -> Void
    let onFinish: () -> Void
    let onEdit: () -> Void

    // Custom swipe: the home list is a ScrollView, not a List, so the SwiftUI
    // .swipeActions modifier is a no-op here. Right = duplicate, left = delete;
    // the action fires on release past the threshold (no persistent open state).
    @State private var offset: CGFloat = 0
    private let threshold: CGFloat = 72
    private var timing: DrinkTimingModel {
        DrinkTimingModel(drink: drink, stomachStatus: stomachStatus)
    }

    private var card: some View {
        HStack(spacing: 12) {
            DrinkIconView(drink: drink, size: 15)
                .font(.system(size: 15))
                .foregroundStyle(Color.appAccent)
                .frame(width: 36, height: 36)
                .background(Color.appAccent.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                Text(drink.name)
                    .font(.appBodyBold)
                    .foregroundStyle(Color.appText)

                Text("\(Int(drink.volume)) ml · \(String(format: "%.1f", locale: germanLocale, drink.abv)) % · \(drink.calories) kcal")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
            }

            Spacer()

            HStack(spacing: 8) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(drink.timestamp.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextMuted)
                    Text("bis \(drink.estimatedFinishedAt.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextMuted)
                    if timing.absorptionFinishedAt.timeIntervalSince(drink.estimatedFinishedAt) > 60 {
                        Text("Aufnahme bis \(timing.absorptionFinishedAt.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))")
                            .font(.appMicro)
                            .foregroundStyle(Color.appTextMuted)
                    }
                }

                if Date() < drink.estimatedFinishedAt {
                    Button(action: onFinish) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(Color.statusGreen)
                            .frame(width: 34, height: 34)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Jetzt fertig")
                }
            }
        }
        .padding(12)
        .homeCard(14)
        .appleLichtkante(cornerRadius: 14)
    }

    var body: some View {
        ZStack {
            // Action hints revealed behind the card while dragging.
            RoundedRectangle(cornerRadius: 14)
                .fill((offset >= 0 ? Color.statusGreen : Color.statusRed).opacity(0.18))
            HStack {
                Label("Duplizieren", systemImage: "plus.square.on.square")
                    .font(.appCaptionBold)
                    .foregroundStyle(Color.statusGreen)
                    .opacity(offset > 8 ? 1 : 0)
                Spacer()
                Label("Entfernen", systemImage: "trash")
                    .font(.appCaptionBold)
                    .foregroundStyle(Color.statusRed)
                    .opacity(offset < -8 ? 1 : 0)
            }
            .labelStyle(.titleAndIcon)
            .padding(.horizontal, 18)

            card
                .offset(x: offset)
                .contentShape(RoundedRectangle(cornerRadius: 14))
                .onTapGesture { onEdit() }
                .contextMenu {
                    Button { onEdit() } label: { Label("Bearbeiten", systemImage: "pencil") }
                    Button { onDuplicate() } label: { Label("Nochmal trinken", systemImage: "plus.square.on.square") }
                    Button { onFinish() } label: { Label("Ausgetrunken", systemImage: "checkmark.circle") }
                    Button(role: .destructive) { onDelete() } label: { Label("Löschen", systemImage: "trash") }
                }
                .gesture(
                    DragGesture(minimumDistance: 20)
                        .onChanged { value in
                            guard abs(value.translation.width) > abs(value.translation.height) else { return }
                            offset = max(-110, min(110, value.translation.width))
                        }
                        .onEnded { value in
                            let dx = value.translation.width
                            if dx > threshold {
                                UINotificationFeedbackGenerator().notificationOccurred(.success)
                                AppAudio.playClick()
                                onDuplicate()
                            } else if dx < -threshold {
                                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                                AppAudio.playClick()
                                onDelete()
                            }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { offset = 0 }
                        }
                )
        }
    }
}

// MARK: - Empty Drink Hint

struct EmptyDrinkHint: View {
    let onAdd: () -> Void

    var body: some View {
        Button(action: onAdd) {
            HStack(spacing: 14) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Color.appAccent)
                    .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Ersten Drink hinzufügen")
                        .font(.appBodyBold)
                        .foregroundStyle(Color.appText)
                    Text("Tippe, um mit der Aufzeichnung zu beginnen")
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.appTextDim)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.appAccent.opacity(0.3), lineWidth: 0.5)
            )
        }
        .buttonStyle(.pressable)
        .contentShape(RoundedRectangle(cornerRadius: 16))
    }
}
