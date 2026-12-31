import SwiftUI
import SwiftData
import UIKit

// MARK: - DayDetailSheet
//
// Presented when the user taps a calendar cell in HistoryView.
// Shows drink list, BAC estimate, stats, and an optional day note with mood.

struct DayDetailSheet: View {

    let date: Date
    let allNotes: [DayNote]
    let profile: UserProfile?

    // Logical day: 06:00 on `date` to 05:59 next day (matches SessionViewModel).
    private let dayStart: Date
    private let dayEnd: Date

    // Live query instead of a snapshot array, so deleting/editing a drink in
    // this sheet updates the list right away instead of only after reopening.
    @Query private var dayDrinks: [Drink]
    // HangoverLog lives in UserDefaults (not observed): mirrored here so the
    // card updates when the answer changes.
    @State private var morningAnswer: MorningFeeling?

    init(date: Date, allNotes: [DayNote], profile: UserProfile?) {
        self.date = date
        self.allNotes = allNotes
        self.profile = profile
        let cal = Calendar.current
        let start = cal.date(bySettingHour: 6, minute: 0, second: 0, of: date) ?? cal.startOfDay(for: date)
        let end = cal.date(byAdding: .day, value: 1, to: start) ?? start
        self.dayStart = start
        self.dayEnd = end
        _dayDrinks = Query(
            filter: #Predicate<Drink> { $0.timestamp >= start && $0.timestamp < end },
            sort: [SortDescriptor(\Drink.timestamp)]
        )
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    // Deletes and duplicates here bypass SessionViewModel, which is the only
    // other place that mirrors drinks into Apple Health. Without this the sample
    // of a drink deleted from the history stays in Health forever.
    @Environment(HealthKitService.self) private var health
    @Query(sort: [SortDescriptor(\VomitEvent.timestamp)]) private var allVomitEvents: [VomitEvent]
    @Query(sort: [SortDescriptor(\MealEvent.timestamp)]) private var allMealEvents: [MealEvent]
    @Query(sort: [SortDescriptor(\BreathalyzerReading.timestamp)]) private var allBreathReadings: [BreathalyzerReading]

    @State private var noteText: String = ""
    @State private var selectedMood: DayMood = .neutral
    @State private var editingDrink: Drink? = nil

    private let cal = Calendar.current

    // MARK: Derived

    private var dayVomitTimes: [Date] {
        allVomitEvents
            .filter { $0.timestamp >= dayStart && $0.timestamp < dayEnd }
            .map(\.timestamp)
    }

    private var dayMeals: [MealEvent] {
        allMealEvents.filter { $0.timestamp >= dayStart && $0.timestamp < dayEnd }
    }

    private var dayBreathReadings: [BreathalyzerReading] {
        allBreathReadings.filter { $0.timestamp >= dayStart && $0.timestamp < dayEnd }
    }

    private var existingNote: DayNote? {
        allNotes.first { cal.isDate($0.dayStart, inSameDayAs: date) }
    }

    // Same inputs as the calendar cell color (DayStats.peakBAC) so both agree;
    // also the context the edit sheet previews on.
    private var dayProjection: BACProjectionInput? {
        profile.map {
            BACProjectionInput(
                drinks: dayDrinks,
                profile: $0,
                stomachStatus: StomachLog.status(forDay: date, fallback: $0.defaultStomachStatus),
                conservative: $0.conservativeForApp,
                vomitTimes: dayVomitTimes,
                mealEvents: dayMeals.map(\.value)
            )
        }
    }

    private var peakBAC: Double {
        guard !dayDrinks.isEmpty, let projection = dayProjection else { return 0 }
        return projection.peakBAC()
    }

    private var bacStatusForDay: BACStatus {
        guard let p = profile else { return BACStatus(bac: peakBAC) }
        return BACStatus(bac: peakBAC, profile: p)
    }
    private var skin: StatusSkin { profile?.statusSkin ?? .standard }

    // MARK: Formatted dates

    private static let dateTitleFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "de_DE")
        fmt.dateFormat = "d. MMMM yyyy"
        return fmt
    }()

    private static let dayOfWeekFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "de_DE")
        fmt.dateFormat = "EEEE"
        return fmt
    }()

    private var dateTitle: String { Self.dateTitleFormatter.string(from: date) }
    private var dayOfWeekLabel: String { Self.dayOfWeekFormatter.string(from: date) }

    private var isToday: Bool { cal.isDateInToday(date) }

    // MARK: Body

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            VStack(spacing: 0) {

                RoundedRectangle(cornerRadius: 2.5)
                    .fill(Color.appBorder)
                    .frame(width: 36, height: 5)
                    .padding(.top, 12)
                    .padding(.bottom, 4)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(dateTitle)
                            .font(.appHeadline)
                            .foregroundStyle(Color.appText)
                        Text(isToday ? "Heute" : dayOfWeekLabel)
                            .font(.appCaption)
                            .foregroundStyle(Color.appTextDim)
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.appTextDim)
                            .frame(width: 32, height: 32)
                            .background(Color.appCard)
                            .clipShape(Circle())
                            .overlay(Circle().strokeBorder(Color.appBorder, lineWidth: 0.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Schließen")
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 16)

                Divider().background(Color.appBorder)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {

                        if dayDrinks.isEmpty {
                            DDSEmptyState()
                        } else {
                            statsCard
                            hangoverCard
                            drinkList
                        }

                        if !dayMeals.isEmpty || !dayBreathReadings.isEmpty { sessionEventsCard }

                        noteCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 40)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .sheet(item: $editingDrink) { drink in
            DrinkEditSheet(
                drink: drink,
                profile: profile,
                onSave: { volume, timestamp, duration in
                    updateDrink(drink, volume: volume, timestamp: timestamp, durationMinutes: duration)
                },
                onDelete: { deleteDrink(drink) }
            )
            // The day's own context, the one its peak is computed from.
            .environment(\.bacSession, dayProjection)
        }
        .onAppear {
            if let note = existingNote {
                noteText    = note.text
                selectedMood = note.mood
            }
        }
        .onDisappear {
            saveNoteIfNeeded()
        }
    }

    // MARK: Stats card

    private var statsCard: some View {
        VStack(spacing: 14) {
            SectionLabel(text: "ZUSAMMENFASSUNG")
            HStack(spacing: 0) {
                DDSStat(
                    icon: "drop.fill",
                    iconColor: bacStatusForDay.color,
                    label: "Spitzen-BAC",
                    value: peakBAC.permilleString,
                    valueColor: bacStatusForDay.color
                )
                Divider()
                    .frame(maxHeight: 48)
                    .background(Color.appBorder)
                DDSStat(
                    icon: "mug.fill",
                    iconColor: Color.appAccent,
                    label: "Drinks",
                    value: "\(dayDrinks.count)",
                    valueColor: Color.appText
                )
                Divider()
                    .frame(maxHeight: 48)
                    .background(Color.appBorder)
                DDSStat(
                    icon: "flame.fill",
                    iconColor: Color.statusOrange,
                    label: "Kalorien",
                    value: "\(dayDrinks.reduce(0) { $0 + $1.calories }) kcal",
                    valueColor: Color.appText
                )
            }
            .padding(.vertical, 12)
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.appBorder, lineWidth: 0.5)
            )

            StatusPill(status: bacStatusForDay, skin: skin)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Hangover card

    private var hangoverCard: some View {
        let night: HangoverNight? = profile.flatMap { p in
            HangoverPredictor.night(
                drinks: dayDrinks,
                profile: p,
                conservative: p.conservativeForApp,
                vomitTimes: dayVomitTimes,
                mealEvents: dayMeals.map(\.value)
            )
        }
        // Learned from the other nights: this day's own answer must not move
        // the forecast it is compared with.
        let correction = HangoverLog.correction(excluding: HangoverLog.key(forDay: date))
        let level: HangoverLevel = night.map { n in
            let water = WaterLog.loggedGlasses(forDay: date).map(Double.init) ?? Double(n.drinksCount) / 2.0
            return HangoverPredictor.predict(
                peakBAC: n.peakBAC,
                durationHours: n.durationHours,
                waterGlasses: water,
                drinksCount: n.drinksCount,
                personalOffset: correction.offset
            )
        } ?? .none
        // Answerable once that morning has come (not for tonight).
        let canAnswer = night != nil && date < Calendar.current.logicalDay(for: Date())

        return VStack(alignment: .leading, spacing: 12) {
        HStack(spacing: 14) {
            Image(systemName: level.symbolName)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(level.color)
                .frame(width: 40, height: 40)
                .background(level.color.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 11))

            VStack(alignment: .leading, spacing: 2) {
                Text("Kater-Prognose")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
                Text(level.label)
                    .font(.appCaptionBold)
                    .foregroundStyle(level.isLethal ? level.color : Color.appText)
                if level.isLethal {
                    Text("Solche Werte sind lebensgefährlich. Im Zweifel Notruf 112.")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextDim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if HangoverLog.isAdapted(correction) {
                    Text("An dich angepasst (\(correction.answers) Morgen)")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextDim)
                }
            }
            Spacer()
        }

            if canAnswer {
                Divider().background(Color.appBorder)
                Text(morningAnswer.map { "Dein Morgen: \($0.label)" } ?? "Wie ging's dir am Morgen danach?")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
                MorningFeelingRow(selected: morningAnswer) { feeling in
                    HangoverLog.record(feeling, forDay: date, night: night)
                    morningAnswer = feeling
                }
            }
        }
        .onAppear { morningAnswer = HangoverLog.entry(forDay: date)?.morningFeeling }
        .padding(14)
        .background(level.isLethal ? level.color.opacity(0.10) : Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(level.isLethal ? level.color.opacity(0.5) : Color.appBorder, lineWidth: level.isLethal ? 1 : 0.5)
        )
    }

    private var sessionEventsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "MAHLZEITEN & MESSUNGEN")
            VStack(spacing: 0) {
                let events = dayMeals.map { DaySessionEvent.meal($0) }
                    + dayBreathReadings.map { DaySessionEvent.reading($0) }
                ForEach(events.sorted { $0.timestamp < $1.timestamp }) { event in
                    HStack(spacing: 12) {
                        Image(systemName: event.icon)
                            .foregroundStyle(event.color)
                            .frame(width: 32, height: 32)
                            .background(event.color.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.title).font(.appCaptionBold).foregroundStyle(Color.appText)
                            Text(event.subtitle).font(.appMicro).foregroundStyle(Color.appTextDim)
                        }
                        Spacer()
                        Text(event.timestamp.formatted(date: .omitted, time: .shortened))
                            .font(.appCaption).foregroundStyle(Color.appTextMuted)
                    }
                    .padding(12)
                    .contextMenu {
                        Button("Eintrag löschen", role: .destructive) {
                            event.delete(from: context)
                            context.saveLogged()
                        }
                    }
                    Divider().background(Color.appBorder)
                }
            }
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.appBorder, lineWidth: 0.5))
        }
    }

    // MARK: Drink list

    private var drinkList: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "GETRÄNKE")
            VStack(spacing: 0) {
                ForEach(Array(dayDrinks.enumerated()), id: \.element.id) { idx, drink in
                    DDSDrinkRow(
                        drink: drink,
                        isNextCalendarDay: !cal.isDate(drink.timestamp, inSameDayAs: date),
                        onEdit: { editingDrink = drink },
                        onDuplicate: { duplicateDrink(drink) },
                        onFinish: { finishDrink(drink) },
                        onDelete: { deleteDrink(drink) }
                    )
                    if idx < dayDrinks.count - 1 {
                        Divider()
                            .background(Color.appBorder)
                            .padding(.leading, 52)
                    }
                }
            }
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.appBorder, lineWidth: 0.5)
            )
            .appleLichtkante(cornerRadius: 14)
        }
    }

    // MARK: Note card

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "NOTIZ")

            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    ForEach(DayMood.allCases, id: \.self) { mood in
                        Button {
                            withAnimation(.appSnappy) {
                                selectedMood = mood
                            }
                        } label: {
                            VStack(spacing: 3) {
                                Text(mood.emoji)
                                    .font(.system(size: 26))
                                Text(mood.label)
                                    .scaledFont(size: 9, weight: .medium)
                                    .foregroundStyle(selectedMood == mood ? Color.appAccent : Color.appTextMuted)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(selectedMood == mood ? Color.appAccent.opacity(0.12) : Color.appCard)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .strokeBorder(
                                        selectedMood == mood ? Color.appAccent : Color.appBorder,
                                        lineWidth: selectedMood == mood ? 1.5 : 0.5
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                TextField("Kurze Notiz zum Abend...", text: $noteText, axis: .vertical)
                    .font(.appBody)
                    .foregroundStyle(Color.appText)
                    .lineLimit(3...6)
                    .padding(12)
                    .background(Color.appCard)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.appBorder, lineWidth: 0.5)
                    )
            }
        }
    }

    // MARK: Drink editing

    // Same calorie scaling as SessionViewModel.updateDrink so edits behave
    // identically no matter where they happen.
    private func updateDrink(_ drink: Drink, volume: Double, timestamp: Date, durationMinutes: Double) {
        guard volume > 0, drink.volume > 0 else { return }
        drink.calories = Int((Double(drink.calories) / drink.volume * volume).rounded())
        drink.volume = volume
        drink.timestamp = timestamp
        drink.drinkDurationMinutes = durationMinutes
        context.saveLogged()
    }

    private func deleteDrink(_ drink: Drink) {
        // Capture before the delete: the model is gone by the time the task runs.
        let id = drink.id
        let timestamp = drink.timestamp
        let mirrorsHealth = profile?.healthKitEnabled == true
        context.delete(drink)
        context.saveLogged()
        if mirrorsHealth {
            Task { await health.removeDrink(id: id, timestamp: timestamp) }
        }
    }

    private func duplicateDrink(_ drink: Drink) {
        let copy = Drink(
            name: drink.name,
            volume: drink.volume,
            abv: drink.abv,
            calories: drink.calories,
            iconName: drink.iconName,
            category: drink.category,
            timestamp: Date(),
            templateID: drink.templateID,
            mixerVolume: drink.mixerVolume,
            mixerWaterContent: drink.mixerWaterContent
        )
        copy.drinkDurationMinutes = drink.drinkDurationMinutes
        context.insert(copy)
        context.saveLogged()
        if profile?.healthKitEnabled == true {
            Task { await health.logDrink(copy) }
        }
    }

    private func finishDrink(_ drink: Drink) {
        drink.finish()
        context.saveLogged()
    }

    // MARK: Save

    private func saveNoteIfNeeded() {
        let trimmed = noteText.trimmingCharacters(in: .whitespaces)
        let isBlank = trimmed.isEmpty && selectedMood == .neutral

        if let existing = existingNote {
            if isBlank {
                // User cleared text and mood: remove the note entirely.
                context.delete(existing)
            } else if existing.text != trimmed || existing.mood != selectedMood {
                existing.text = trimmed
                existing.mood = selectedMood
            } else {
                return // nothing changed, skip the write
            }
        } else {
            guard !isBlank else { return }
            context.insert(DayNote(dayStart: date, text: trimmed, mood: selectedMood))
        }
        context.saveLogged()
    }
}

// MARK: - Sub-views

private enum DaySessionEvent: Identifiable {
    case meal(MealEvent)
    case reading(BreathalyzerReading)

    var id: UUID {
        switch self {
        case .meal(let event): return event.id
        case .reading(let reading): return reading.id
        }
    }
    var timestamp: Date {
        switch self {
        case .meal(let event): return event.timestamp
        case .reading(let reading): return reading.timestamp
        }
    }
    var icon: String {
        switch self {
        case .meal(let event): return event.impact.icon
        case .reading: return "wind"
        }
    }
    var color: Color {
        switch self {
        case .meal: return Color.statusGreen
        case .reading: return Color.statusOrange
        }
    }
    var title: String {
        switch self {
        case .meal(let event): return event.name.isEmpty ? event.impact.title : event.name
        case .reading(let reading): return "Gemessen: \(reading.measuredBAC.permilleString)"
        }
    }
    var subtitle: String {
        switch self {
        case .meal(let event): return event.impact.title
        case .reading(let reading): return "App-Schätzung: \(reading.estimatedBAC.permilleString)"
        }
    }
    func delete(from context: ModelContext) {
        switch self {
        case .meal(let event): context.delete(event)
        case .reading(let reading): context.delete(reading)
        }
    }
}

private struct DDSStat: View {
    let icon: String
    let iconColor: Color
    let label: String
    let value: String
    let valueColor: Color

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(iconColor)
            Text(value)
                .font(.appBodyBold)
                .foregroundStyle(valueColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(label)
                .font(.appMicro)
                .foregroundStyle(Color.appTextDim)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 8)
    }
}

private struct DDSDrinkRow: View {
    let drink: Drink
    // True for drinks logged after midnight that belong to this logical day.
    let isNextCalendarDay: Bool
    let onEdit: () -> Void
    let onDuplicate: () -> Void
    let onFinish: () -> Void
    let onDelete: () -> Void

    // Same custom-swipe approach as Home's DrinkRowView: this list is a VStack
    // inside a ScrollView, not a List, so .swipeActions is a no-op here.
    @State private var offset: CGFloat = 0
    private let threshold: CGFloat = 72

    private static let timeFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "de_DE")
        fmt.dateFormat = "HH:mm"
        return fmt
    }()

    private var timeLabel: String { Self.timeFormatter.string(from: drink.timestamp) }

    private var row: some View {
        HStack(spacing: 12) {
            DrinkIconView(drink: drink, size: 14)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.appAccent)
                .frame(width: 36, height: 36)
                .background(Color.appAccent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 9))

            VStack(alignment: .leading, spacing: 2) {
                Text(drink.name)
                    .font(.appBody)
                    .foregroundStyle(Color.appText)
                Text("\(Int(drink.volume)) ml · \(String(format: "%.1f", locale: germanLocale, drink.abv)) %")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
            }

            Spacer()

            HStack(spacing: 3) {
                Text(timeLabel)
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextMuted)
                    .monospacedDigit()
                if isNextCalendarDay {
                    Text("+1")
                        .scaledFont(size: 8, weight: .semibold)
                        .foregroundStyle(Color.appAccent)
                        .baselineOffset(4)
                }
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Color.appTextMuted)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.appCard)
        .contentShape(Rectangle())
    }

    var body: some View {
        ZStack {
            HStack {
                Spacer()
                Label("Löschen", systemImage: "trash")
                    .font(.appCaptionBold)
                    .foregroundStyle(Color.statusRed)
                    .opacity(offset < -8 ? 1 : 0)
            }
            .padding(.horizontal, 18)
            .background(Color.statusRed.opacity(offset < -8 ? 0.14 : 0))

            row
                .offset(x: offset)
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
                            offset = min(0, max(-110, value.translation.width))
                        }
                        .onEnded { value in
                            if value.translation.width < -threshold {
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

private struct DDSEmptyState: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(Color.appTextMuted)
            Text("Kein Alkohol an diesem Tag.")
                .font(.appCaption)
                .foregroundStyle(Color.appTextMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}
