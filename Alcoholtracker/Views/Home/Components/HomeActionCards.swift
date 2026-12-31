import SwiftUI
import SwiftData
import Charts
import UIKit

// Split out of HomeView.swift unchanged; only `private` on the top-level
// types was dropped so the files can see each other.

// MARK: - Stomach Status Picker

struct StomachStatusPicker: View {
    let session: SessionViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "MAGEN")
            StomachChipRow(session: session, spacing: 8)
        }
    }
}

struct StomachChipRow: View {
    let session: SessionViewModel
    let spacing: CGFloat

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(StomachStatus.allCases, id: \.self) { status in
                StomachChip(
                    status: status,
                    isSelected: session.stomachStatus == status,
                    onSelect: { session.stomachStatus = status }
                )
            }
        }
        // Every chip as tall as the tallest, so the labels line up.
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct StomachChip: View {
    let status: StomachStatus
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 6) {
                Image(systemName: status.symbolName)
                    .font(.system(size: 11, weight: .medium))
                Text(status.localizedName)
                    .font(.appCaption)
                    // "Leicht gefüllt" wrapped onto two lines next to one-line
                    // "Leer" and "Satt": shrink a little instead.
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(isSelected ? Color.appBackground : Color.appTextDim)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 9)
            .background(isSelected ? Color.appAccent : Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(
                        isSelected ? Color.appAccent : Color.appBorder,
                        lineWidth: 0.5
                    )
            )
        }
        .buttonStyle(.pressable)
        .animation(.appSnappy, value: isSelected)
    }
}

// MARK: - Meal and breathalyser session events

struct MealActionCard: View {
    let session: SessionViewModel
    @State private var showSheet = false

    private var latest: MealEvent? { session.mealEvents.last }

    var body: some View {
        Button { showSheet = true } label: {
            HStack(spacing: 13) {
                Image(systemName: "fork.knife.circle.fill")
                    .font(.system(size: 25))
                    .foregroundStyle(Color.statusGreen)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Essen protokollieren")
                        .font(.appBodyBold)
                        .foregroundStyle(Color.appText)
                    Text(latest.map { "Zuletzt: \($0.name.isEmpty ? $0.impact.title : $0.name) · \($0.timestamp.formatted(date: .omitted, time: .shortened))" }
                         ?? "Wirkt nur auf noch nicht aufgenommenen Alkohol")
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Color.appAccent)
            }
            .padding(15)
            .homeCard(16)
        }
        .buttonStyle(.pressable)
        .sheet(isPresented: $showSheet) { MealLoggingSheet(session: session) }
    }
}

struct MealLoggingSheet: View {
    let session: SessionViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var impact: MealImpact = .lightMeal
    @State private var customName = ""
    @State private var timestamp = Date()

    var body: some View {
        NavigationStack {
            Form {
                Section("Was hast du gegessen?") {
                    ForEach(MealImpact.allCases) { item in
                        Button {
                            impact = item
                        } label: {
                            HStack {
                                Label(item.title, systemImage: item.icon)
                                Spacer()
                                if impact == item { Image(systemName: "checkmark").foregroundStyle(Color.appAccent) }
                            }
                        }
                        .foregroundStyle(Color.appText)
                    }
                    TextField("Eigener Name, optional", text: $customName)
                }
                Section("Zeitpunkt") {
                    DatePicker("Gegessen um", selection: $timestamp, in: ...Date(), displayedComponents: [.date, .hourAndMinute])
                }
                Section {
                    Text("Essen senkt keinen bereits aufgenommenen Alkohol. Die App verlängert ausschließlich die verbleibende Aufnahmezeit und berechnet Peak und Fahrbereit-Zeit neu.")
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                }
                if !session.mealEvents.isEmpty {
                    Section {
                        Button("Letzten Eintrag entfernen", role: .destructive) {
                            session.removeLastMeal()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Mahlzeit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        session.logMeal(impact: impact, name: customName, at: timestamp)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct BreathalyzerCard: View {
    let session: SessionViewModel
    @State private var showSheet = false

    private var estimateRange: String {
        breathalyzerEstimateRange(bac: session.currentBAC)
    }

    var body: some View {
        Button { showSheet = true } label: {
            HStack(spacing: 13) {
                Image(systemName: "wind")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color.statusOrange)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Atemalkohol-Messung")
                        .font(.appBodyBold)
                        .foregroundStyle(Color.appText)
                    if let reading = session.latestBreathalyzerReading {
                        Text("Gemessen \(reading.measuredBAC.permilleString) · Schätzung \(reading.estimatedBAC.permilleString)")
                            .font(.appCaption)
                            .foregroundStyle(Color.appTextDim)
                    } else {
                        Text("Orientierungsbereich der Schätzung: \(estimateRange)")
                            .font(.appCaption)
                            .foregroundStyle(Color.appTextDim)
                    }
                }
                Spacer()
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Color.appAccent)
            }
            .padding(15)
            .homeCard(16)
        }
        .buttonStyle(.pressable)
        .sheet(isPresented: $showSheet) { BreathalyzerLoggingSheet(session: session) }
    }
}

struct BreathalyzerLoggingSheet: View {
    let session: SessionViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var valueText = ""
    @State private var note = ""
    @State private var timestamp = Date()
    // Many breathalysers show mg/l (Atemalkohol). Remembered per device.
    @AppStorage("breathalyzerUnitMgL") private var unitMgL = false

    private var typed: Double? {
        Double(valueText.replacingOccurrences(of: ",", with: "."))
    }

    // Stored and compared in ‰. German conversion: 0,25 mg/l Atemalkohol = 0,5 ‰.
    private var value: Double? {
        typed.map { unitMgL ? $0 * 2 : $0 }
    }

    private var estimateRange: String {
        breathalyzerEstimateRange(bac: session.currentBAC)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Gemessener Wert") {
                    Picker("Einheit", selection: $unitMgL) {
                        Text("‰ (Blut)").tag(false)
                        Text("mg/l (Atem)").tag(true)
                    }
                    .pickerStyle(.segmented)
                    HStack {
                        TextField("0,00", text: $valueText)
                            .keyboardType(.decimalPad)
                            .font(.system(.title2, design: .rounded, weight: .bold))
                        Text(unitMgL ? "mg/l" : "‰").foregroundStyle(Color.appTextDim)
                    }
                    if unitMgL, let value {
                        LabeledContent("Entspricht etwa", value: value.permilleString)
                    }
                    DatePicker("Gemessen um", selection: $timestamp, in: ...Date(), displayedComponents: [.date, .hourAndMinute])
                    TextField("Notiz oder Gerät, optional", text: $note)
                }
                Section("Vergleich") {
                    LabeledContent("Aktuelle App-Schätzung", value: session.currentBAC.permilleString)
                    LabeledContent("Orientierungsbereich", value: estimateRange)
                    Text("Der Messwert ersetzt die Schätzung nicht und wird niemals automatisch als Nachweis der Fahrtüchtigkeit verwendet.")
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                }
                if let latest = session.latestBreathalyzerReading {
                    Section("Letzte Messung") {
                        LabeledContent("Gemessen", value: latest.measuredBAC.permilleString)
                        LabeledContent("Damals geschätzt", value: latest.estimatedBAC.permilleString)
                        Button("Messung entfernen", role: .destructive) {
                            session.removeBreathalyzerReading(latest)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Atemalkohol")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        guard let value else { return }
                        session.logBreathalyzerReading(measuredBAC: value, note: note, at: timestamp)
                        dismiss()
                    }
                    .disabled(value.map { $0 < 0 || $0 > 5 } ?? true)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Übergeben (tactical vomit) action

struct VomitActionCard: View {
    let session: SessionViewModel
    @State private var showConfirm = false

    private var count: Int { session.vomitEvents.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "ÜBERGEBEN")
            HStack(spacing: 12) {
                Image(systemName: "arrow.up.heart.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.statusOrange)
                    .frame(width: 30, height: 30)
                    .background(Color.statusOrange.opacity(0.13))
                    .clipShape(RoundedRectangle(cornerRadius: 9))

                VStack(alignment: .leading, spacing: 1) {
                    Text(count == 0 ? "Übergeben loggen" : "\(count)x geloggt")
                        .font(.appBody)
                        .foregroundStyle(Color.appText)
                    Text("Entfernt noch nicht aufgenommenen Alkohol aus dem Magen")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextMuted)
                        .lineLimit(2)
                }

                Spacer()

                if count > 0 {
                    Button {
                        session.removeLastVomit()
                    } label: {
                        Image(systemName: "arrow.uturn.backward.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(Color.appTextDim)
                    }
                    .buttonStyle(.pressableChip)
                    .accessibilityLabel("Letztes Übergeben rückgängig")
                }

                Button {
                    showConfirm = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(Color.statusOrange)
                }
                .buttonStyle(.pressableChip)
                .accessibilityLabel("Übergeben loggen")
            }
            .padding(14)
            .homeCard(14)
        }
        .confirmationDialog("Übergeben loggen?", isPresented: $showConfirm, titleVisibility: .visible) {
            Button("Übergeben loggen") { session.logVomit() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Nur noch nicht ins Blut aufgenommener Alkohol wird entfernt. Der aktuelle Promillewert ändert sich dadurch nicht sprunghaft.")
        }
    }
}
