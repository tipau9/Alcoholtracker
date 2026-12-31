import SwiftUI

// MARK: - AmountInputSheet
// Long-press sheet for adjusting drink volume before adding.
// Shows category-appropriate serving size presets above a continuous slider.

struct AmountInputSheet: View {

    let template: DrinkTemplate
    let profile: UserProfile?
    let onAdd: (Drink) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var volume: Double
    @State private var volumeText: String
    @State private var selectedPresetID: UUID? = nil
    @State private var startTime = Date()
    @State private var durationMinutes: Double = 0

    private let presets: [ServingSize]
    private let sliderRange: ClosedRange<Double>

    init(template: DrinkTemplate, profile: UserProfile?, onAdd: @escaping (Drink) -> Void) {
        self.template = template
        self.profile  = profile
        self.onAdd    = onAdd
        self.presets  = ServingSize.presets(for: template.category)

        let baseRange: ClosedRange<Double>
        switch template.category {
        case .beer, .cider, .mixed, .water, .softDrink, .juice, .coffeeTea, .milk:
            baseRange = 100...2000
        case .wine, .sparkling, .fortified:  baseRange = 50...750
        case .spirits, .liqueur:             baseRange = 5...200
        case .shot:                          baseRange = 5...100
        case .cocktail, .other:              baseRange = 50...600
        }

        // Start from the user's last chosen size for this drink (so "Dose", "Flasche
        // 0,5 L", ... is remembered), falling back to the template's nominal volume.
        // A bottle of spirits or wine (e.g. a scanned 0,7 l vodka) is a package,
        // not a serving: it starts at one glass instead.
        let serving: Double?
        switch template.category {
        case .spirits, .liqueur:       serving = 40
        case .wine, .fortified:        serving = 200
        case .sparkling:               serving = 100
        default:                       serving = nil
        }
        let nominal = serving.map { template.volume > 2 * $0 ? $0 : template.volume } ?? template.volume
        let preferred = ServingSizeMemory.volume(for: template.id) ?? nominal
        let largestPreset = self.presets.map(\.volumeML).max() ?? 0
        let upperBound = max(baseRange.upperBound, preferred, template.volume, largestPreset, 5000)
        let range = baseRange.lowerBound...upperBound
        self.sliderRange = range

        let clamped = min(range.upperBound, max(range.lowerBound, preferred))
        self._volume = State(initialValue: clamped)
        self._volumeText = State(initialValue: "\(Int(clamped))")

        // Use the already-created presets array so UUIDs match
        let initial = self.presets.first { abs($0.volumeML - clamped) < 0.5 }
        self._selectedPresetID = State(initialValue: initial?.id)
    }

    private var isValid: Bool { volume > 0 }

    @Environment(\.bacSession) private var bacSession

    // Peak after this drink or how much it adds (setting): same volume, ABV,
    // category and duration that "Hinzufügen" logs.
    private var bacContribution: Double? {
        bacSession?.preview(volume: volume, abv: template.abv, category: template.category,
                            drinkDurationMinutes: durationMinutes)
    }

    private var autoDurationMinutes: Double {
        DrinkDurationEstimator.estimate(category: template.category, volumeML: volume)
    }

    private var effectiveDurationMinutes: Double {
        durationMinutes > 0 ? durationMinutes : autoDurationMinutes
    }

    private var estimatedEndTime: Date {
        startTime.addingTimeInterval(effectiveDurationMinutes * 60)
    }

    private var absorptionEndTime: Date {
        let window = BACCalculator.absorptionWindowMinutes(
            category: template.category,
            volumeML: volume,
            drinkDurationMinutes: durationMinutes,
            // The session's stomach, as the logged drink will see it.
            gastric: (bacSession?.stomachStatus ?? profile?.defaultStomachStatus ?? .light).absorptionMinutes
        )
        return startTime.addingTimeInterval(window * 60)
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            VStack(spacing: 0) {

                // Handle
                RoundedRectangle(cornerRadius: 2.5)
                    .fill(Color.appBorder)
                    .frame(width: 36, height: 5)
                    .padding(.top, 12)
                    .padding(.bottom, 4)

                // Drink header
                HStack(spacing: 14) {
                    DrinkIconView(template: template, size: 18)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.appAccent)
                        .frame(width: 40, height: 40)
                        .background(Color.appAccent.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(template.name)
                            .font(.appBodyBold)
                            .foregroundStyle(Color.appText)
                        Text("\(String(format: "%.1f", locale: germanLocale, template.abv)) % Alk.")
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
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 16)

                Divider().background(Color.appBorder)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {

                        // Serving size preset grid
                        if !presets.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionLabel(text: "GRÖSSE WÄHLEN")
                                LazyVGrid(
                                    columns: Array(
                                        repeating: GridItem(.flexible(), spacing: 10),
                                        count: 3
                                    ),
                                    spacing: 10
                                ) {
                                    ForEach(presets) { preset in
                                        AISServingSizeCell(
                                            preset: preset,
                                            isSelected: selectedPresetID == preset.id,
                                            onTap: {
                                                withAnimation(.appSnappy) {
                                                    volume = preset.volumeML
                                                    volumeText = "\(Int(preset.volumeML))"
                                                    selectedPresetID = preset.id
                                                }
                                            }
                                        )
                                    }
                                }
                            }
                        }

                        // Volume display and custom slider
                        VStack(alignment: .leading, spacing: 10) {
                            SectionLabel(text: "EIGENE MENGE")

                            HStack(alignment: .lastTextBaseline, spacing: 4) {
                                TextField("0", text: $volumeText)
                                    .keyboardType(.numberPad)
                                    .font(.system(size: 48, weight: .light, design: .serif))
                                    .foregroundStyle(Color.appText)
                                    .monospacedDigit()
                                    .frame(maxWidth: 150)
                                    .onChange(of: volumeText) { _, newValue in
                                        let filtered = newValue.filter(\.isNumber)
                                        if filtered != newValue {
                                            volumeText = filtered
                                            return
                                        }
                                        guard let typed = Double(filtered), typed > 0 else { return }
                                        volume = typed
                                        selectedPresetID = presets.first { abs($0.volumeML - typed) < 0.5 }?.id
                                    }
                                Text("ml")
                                    .scaledFont(size: 16, weight: .regular)
                                    .foregroundStyle(Color.appTextDim)
                                    .padding(.bottom, 4)
                                Spacer()
                                if selectedPresetID == nil {
                                    Text("Eigene Menge")
                                        .scaledFont(size: 10, weight: .medium)
                                        .tracking(1)
                                        .foregroundStyle(Color.appAccent)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.appAccent.opacity(0.12))
                                        .clipShape(Capsule())
                                }
                            }

                            Slider(value: $volume, in: sliderRange)
                                .tint(Color.appAccent)
                                .sensoryFeedback(.selection, trigger: Int(volume / 10))
                                .onChange(of: volume) { _, newValue in
                                    volumeText = "\(Int(newValue.rounded()))"
                                    if let id = selectedPresetID,
                                       let preset = presets.first(where: { $0.id == id }),
                                       abs(preset.volumeML - newValue) > 5 {
                                        selectedPresetID = nil
                                    }
                                }

                            HStack {
                                Text("\(Int(sliderRange.lowerBound)) ml")
                                    .font(.appMicro)
                                    .foregroundStyle(Color.appTextDim)
                                Spacer()
                                Text("\(Int(sliderRange.upperBound)) ml")
                                    .font(.appMicro)
                                    .foregroundStyle(Color.appTextDim)
                            }
                        }

                        // Drinking duration ("verzögerter Start" / sipping)
                        VStack(alignment: .leading, spacing: 10) {
                            SectionLabel(text: "START")
                            // One tap for the usual "forgot to log it" cases; the wheel
                            // below stays for an exact time.
                            StartTimeChipRow(startTime: $startTime)
                            DatePicker("", selection: $startTime, displayedComponents: [.hourAndMinute])
                                .datePickerStyle(.wheel)
                                .labelsHidden()
                                .frame(maxWidth: .infinity)
                                .background(Color.appCard)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .strokeBorder(Color.appBorder, lineWidth: 0.5)
                                )
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            SectionLabel(text: "TRINKDAUER")
                            DurationChipRow(
                                durationMinutes: $durationMinutes,
                                estimatedMinutes: autoDurationMinutes
                            )
                            Text("Fertig ca. \(estimatedEndTime.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute()))")
                                .font(.appMicro)
                                .foregroundStyle(Color.appTextMuted)
                            Text("Aufnahme ca. bis \(absorptionEndTime.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute()))")
                                .font(.appMicro)
                                .foregroundStyle(Color.appTextMuted)
                        }

                        // BAC preview
                        if let bac = bacContribution {
                            HStack(spacing: 12) {
                                Image(systemName: "gauge.with.dots.needle.33percent")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(Color.appAccent)
                                    .frame(width: 32, height: 32)
                                    .background(Color.appAccent.opacity(0.10))
                                    .clipShape(RoundedRectangle(cornerRadius: 9))
                                Text(BACProjectionInput.previewLabel)
                                    .font(.appCaption)
                                    .foregroundStyle(Color.appTextDim)
                                Spacer()
                                Text(BACProjectionInput.previewText(bac))
                                    .font(.appCaptionBold)
                                    .foregroundStyle(Color.statusOrange)
                                    .contentTransition(.numericText())
                            }
                            .padding(14)
                            .background(Color.appCard)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(Color.appBorder, lineWidth: 0.5)
                            )
                        }

                        PrimaryButton(
                            title: "Hinzufügen",
                            icon: "plus",
                            isDisabled: !isValid
                        ) {
                            // Remember this size for next time (auto-selected then).
                            ServingSizeMemory.save(volume: volume, for: template.id)
                            let drink = Drink.from(template: template, volume: volume, timestamp: startTime)
                            drink.drinkDurationMinutes = durationMinutes
                            onAdd(drink)
                            dismiss()
                        }

                        Color.clear.frame(height: 4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
    }
}

// MARK: - Serving size cell

private struct AISServingSizeCell: View {
    let preset: ServingSize
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 5) {
                Image(systemName: preset.icon)
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(isSelected ? Color.appAccent : Color.appTextDim)

                Text(preset.name)
                    .scaledFont(size: 11, weight: .semibold)
                    .foregroundStyle(isSelected ? Color.appAccent : Color.appText)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Text("\(Int(preset.volumeML)) ml")
                    .scaledFont(size: 10)
                    .foregroundStyle(Color.appTextDim)
                    .monospacedDigit()

                if let desc = preset.description {
                    Text(desc)
                        .scaledFont(size: 9)
                        .foregroundStyle(Color.appTextDim.opacity(0.8))
                        .lineLimit(1)
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 80)
            .background(isSelected ? Color.appAccent.opacity(0.10) : Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(
                        isSelected ? Color.appAccent : Color.appBorder,
                        lineWidth: isSelected ? 1.5 : 0.5
                    )
            )
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }
}

// MARK: - Start time chips

private struct StartTimeChipRow: View {
    @Binding var startTime: Date

    private let options: [(String, Int)] = [
        ("Jetzt", 0), ("vor 15 min", 15), ("vor 30 min", 30), ("vor 1 Std", 60),
    ]

    var body: some View {
        let minutesAgo = Int((Date().timeIntervalSince(startTime) / 60).rounded())
        HStack(spacing: 8) {
            ForEach(options, id: \.1) { option in
                let isSelected = minutesAgo == option.1
                Button {
                    startTime = Date().addingTimeInterval(-Double(option.1) * 60)
                } label: {
                    Text(option.0)
                        .font(.appCaption)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(isSelected ? Color.appBackground : Color.appTextDim)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(isSelected ? Color.appAccent : Color.appCard)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(isSelected ? Color.appAccent : Color.appBorder, lineWidth: 0.5)
                        )
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .animation(.appSnappy, value: isSelected)
            }
        }
    }
}
