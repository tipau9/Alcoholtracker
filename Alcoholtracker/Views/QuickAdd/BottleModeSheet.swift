import SwiftUI

// MARK: - BottleModeSheet
// Two-step flow:
//   Step 1: template search (when no template pre-selected)
//   Step 2: bottle level UI

struct BottleModeSheet: View {

    let profile: UserProfile?
    let allTemplates: [DrinkTemplate]
    let onAdd: (DrinkTemplate, Double, Double, Double, Date) -> Void  // template, bottleSize, startLevel, currentLevel, start

    @Environment(\.dismiss) private var dismiss
    @State private var selectedTemplate: DrinkTemplate? = nil
    @State private var searchQuery = ""

    var body: some View {
        if let template = selectedTemplate {
            BottleLevelView(
                template: template,
                profile: profile,
                onAdd: { size, start, current, startTime in
                    onAdd(template, size, start, current, startTime)
                    dismiss()
                },
                onBack: { selectedTemplate = nil }
            )
        } else {
            BottleTemplatePickerView(
                allTemplates: allTemplates,
                searchQuery: $searchQuery,
                onSelect: { selectedTemplate = $0 },
                onDismiss: { dismiss() }
            )
        }
    }
}

// MARK: - Template Picker (Step 1)

private struct BottleTemplatePickerView: View {

    let allTemplates: [DrinkTemplate]
    @Binding var searchQuery: String
    let onSelect: (DrinkTemplate) -> Void
    let onDismiss: () -> Void
    @FocusState private var searchFocused: Bool

    private var bottleTemplates: [DrinkTemplate] {
        allTemplates.filter(\.isBottleModeEligible)
    }

    private var results: [DrinkTemplate] {
        if searchQuery.isEmpty { return Array(bottleTemplates.prefix(60)) }
        let q = searchQuery.lowercased()
        return Array(bottleTemplates.lazy.filter { $0.name.localizedStandardContains(q) }.prefix(40))
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Aus Flasche")
                            .font(.appHeadline)
                            .foregroundStyle(Color.appText)
                        Text("Welches Getränk ist in der Flasche?")
                            .font(.appCaption)
                            .foregroundStyle(Color.appTextDim)
                    }
                    Spacer()
                    Button { onDismiss() } label: {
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
                .padding(.top, 16)
                .padding(.bottom, 12)

                HStack {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14))
                        .foregroundStyle(Color.appTextDim)
                    TextField("Getränk suchen...", text: $searchQuery)
                        .font(.appBody)
                        .foregroundStyle(Color.appText)
                        .focused($searchFocused)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.appCard)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.appBorder, lineWidth: 0.5))
                .contentShape(RoundedRectangle(cornerRadius: 12))
                .onTapGesture { searchFocused = true }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

                Divider().background(Color.appBorder)

                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        if results.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "waterbottle")
                                    .font(.system(size: 28, weight: .light))
                                    .foregroundStyle(Color.appTextMuted)
                                Text("Keine Flaschen-Produkte gefunden")
                                    .font(.appCaptionBold)
                                    .foregroundStyle(Color.appText)
                                Text("Aus Flasche ist nur für Produkte gedacht, die realistisch als einzelne Flasche getrunken werden.")
                                    .font(.appMicro)
                                    .foregroundStyle(Color.appTextMuted)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(.horizontal, 28)
                            .padding(.vertical, 40)
                        }
                        ForEach(results) { template in
                            Button { onSelect(template) } label: {
                                HStack(spacing: 14) {
                                    DrinkIconView(template: template, size: 16)
                                        .font(.system(size: 16, weight: .medium))
                                        .foregroundStyle(Color.appAccent)
                                        .frame(width: 36, height: 36)
                                        .background(Color.appAccent.opacity(0.1))
                                        .clipShape(RoundedRectangle(cornerRadius: 9))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(template.name)
                                            .font(.appBody)
                                            .foregroundStyle(Color.appText)
                                            .lineLimit(1)
                                        Text("\(template.abv.deFormatted(1))% vol")
                                            .font(.appCaption)
                                            .foregroundStyle(Color.appTextDim)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color.appTextMuted)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                            }
                            .buttonStyle(.plain)
                            Divider().background(Color.appBorder).padding(.leading, 66)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
    }
}

private extension DrinkTemplate {
    var isBottleModeEligible: Bool {
        switch category {
        case .cocktail, .shot, .coffeeTea, .milk:
            return false
        case .beer, .wine, .sparkling, .spirits, .liqueur, .mixed, .cider, .fortified, .water, .softDrink, .juice:
            return !nameLooksLikeNonBottleServing
        case .other:
            return nameLooksLikeBottleServing
        }
    }

    private var nameLooksLikeBottleServing: Bool {
        let n = name.lowercased()
        return ["flasche", "bottle", "0,", "0.", "liter", " litre", " l"].contains { n.contains($0) }
    }

    private var nameLooksLikeNonBottleServing: Bool {
        let n = name.lowercased()
        return [
            "dose", "can", "glas", "glass", "pint", "stange", "kölschglas",
            "koelschglas", "becher", "krug", "maß", "mass", "vom fass",
            "draft", "draught", "zapf", "shot", "stamper"
        ].contains { n.contains($0) }
    }
}

// MARK: - Bottle Level UI (Step 2)

private struct BottleLevelView: View {

    let template: DrinkTemplate
    let profile: UserProfile?
    let onAdd: (Double, Double, Double, Date) -> Void  // bottleSize, startLevel, currentLevel, start
    let onBack: () -> Void

    @State private var bottleSize: Double
    @State private var startLevel: Double
    @State private var currentLevel: Double
    @State private var startTime = Date()

    init(template: DrinkTemplate, profile: UserProfile?, onAdd: @escaping (Double, Double, Double, Date) -> Void, onBack: @escaping () -> Void) {
        self.template = template
        self.profile = profile
        self.onAdd = onAdd
        self.onBack = onBack
        // Same bottle as last time, at the level it was left (survives a relaunch);
        // an emptied bottle means a fresh, full one.
        let memory = BottleMemory.last(for: template.id)
        _bottleSize = State(initialValue: memory?.size
            ?? template.category.defaultBottleSize(nominal: template.volume,
                                                   extra: DrinkDatabase.packageVolumes(template.name)))
        let level = (memory?.level).flatMap { $0 > 0.01 ? $0 : nil } ?? 1.0
        _startLevel = State(initialValue: level)
        _currentLevel = State(initialValue: level)
    }

    private var consumedML: Double { max(0, (startLevel - currentLevel) * bottleSize) }
    @Environment(\.bacSession) private var bacSession

    // Peak after the poured amount or how much it adds (setting), like every
    // other add sheet.
    private var promillePreview: Double {
        bacSession?.preview(volume: consumedML, abv: template.abv, category: template.category,
                            drinkDurationMinutes: BottleMemory.pourMinutes(since: startTime),
                            startedAt: startTime) ?? 0
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            VStack(spacing: 0) {

                // Header
                HStack {
                    Button { onBack() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.appAccent)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 8)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(template.name)
                            .font(.appBodyBold)
                            .foregroundStyle(Color.appText)
                            .lineLimit(1)
                        Text("\(template.abv.deFormatted(1))% vol")
                            .font(.appCaption)
                            .foregroundStyle(Color.appTextDim)
                    }
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 10)

                // Result card + Add button (always visible)
                VStack(spacing: 10) {
                    HStack(spacing: 0) {
                        VStack(spacing: 2) {
                            Text("\(Int(consumedML))")
                                .font(.system(size: 30, weight: .light, design: .serif))
                                .foregroundStyle(Color.appText)
                                .monospacedDigit()
                            Text("ml getrunken")
                                .font(.appMicro)
                                .foregroundStyle(Color.appTextMuted)
                        }
                        .frame(maxWidth: .infinity)
                        Rectangle().fill(Color.appBorder).frame(width: 0.5, height: 40)
                        VStack(spacing: 2) {
                            Text(BACProjectionInput.previewText(promillePreview))
                                .font(.system(size: 30, weight: .light, design: .serif))
                                .foregroundStyle(Color.appAccent)
                                .monospacedDigit()
                            Text(BACProjectionInput.previewLabel)
                                .font(.appMicro)
                                .foregroundStyle(Color.appTextMuted)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.vertical, 12)
                    .background(Color.appCard)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.appBorder, lineWidth: 0.5))

                    Button {
                        if consumedML > 0 { onAdd(bottleSize, startLevel, currentLevel, startTime) }
                    } label: {
                        Text(consumedML > 0 ? "Hinzufügen" : "Pegelstand einstellen")
                            .font(.appBodyBold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(consumedML > 0 ? Color.appAccent : Color.appCard)
                            .foregroundStyle(consumedML > 0 ? Color.white : Color.appTextMuted)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .disabled(consumedML <= 0)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)

                Divider().background(Color.appBorder)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {

                        // Bottle size selector
                        VStack(alignment: .leading, spacing: 8) {
                            Text("FLASCHENGRÖSSE")
                                .scaledFont(size: 10, weight: .medium)
                                .tracking(2)
                                .foregroundStyle(Color.appTextMuted)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(template.category.bottleSizes(nominal: template.volume,
                                                                          extra: DrinkDatabase.packageVolumes(template.name)), id: \.volumeML) { size in
                                        Button {
                                            bottleSize = size.volumeML
                                            startLevel = 1.0
                                            currentLevel = 1.0
                                        } label: {
                                            Text(size.label)
                                                .scaledFont(size: 12, weight: .medium)
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 8)
                                                .background(bottleSize == size.volumeML ? Color.appAccent.opacity(0.18) : Color.appCard)
                                                .foregroundStyle(bottleSize == size.volumeML ? Color.appAccent : Color.appTextDim)
                                                .clipShape(Capsule())
                                                .overlay(Capsule().strokeBorder(bottleSize == size.volumeML ? Color.appAccent : Color.appBorder, lineWidth: 1))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }

                        // Bottle visual + sliders
                        HStack(spacing: 20) {
                            BottleGraphic(startLevel: startLevel, currentLevel: currentLevel)
                                .frame(width: 72, height: 260)

                            VStack(spacing: 20) {
                                // Start level buttons
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text("Vorher war die Flasche...")
                                            .font(.appCaption)
                                            .foregroundStyle(Color.appText)
                                        Spacer()
                                        Text("\(Int((startLevel * 100).rounded()))%")
                                            .scaledFont(size: 13, weight: .semibold, design: .serif)
                                            .foregroundStyle(Color.appTextDim)
                                            .monospacedDigit()
                                    }
                                    Slider(
                                        value: Binding(
                                            get: { startLevel },
                                            set: { v in
                                                startLevel = v
                                                if currentLevel > startLevel { currentLevel = startLevel }
                                            }
                                        ),
                                        in: 0.01...1, step: 0.01
                                    )
                                    .tint(Color.appTextDim)
                                    .sensoryFeedback(.selection, trigger: Int((startLevel * 20).rounded()))
                                    LevelButtons(
                                        levels: [1.0, 0.75, 0.5, 0.25],
                                        selected: startLevel,
                                        onSelect: { v in
                                            startLevel = v
                                            if currentLevel > startLevel { currentLevel = startLevel }
                                        }
                                    )
                                }

                                // Current level slider + buttons
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text("Jetzt ist sie...")
                                            .font(.appCaption)
                                            .foregroundStyle(Color.appText)
                                        Spacer()
                                        Text("\(Int((currentLevel * 100).rounded()))%")
                                            .scaledFont(size: 13, weight: .semibold, design: .serif)
                                            .foregroundStyle(Color.appAccent)
                                            .monospacedDigit()
                                    }
                                    Slider(value: $currentLevel, in: 0...startLevel, step: 0.01)
                                        .tint(Color.appAccent)
                                        .sensoryFeedback(.selection, trigger: Int((currentLevel * 20).rounded()))
                                    LevelButtons(
                                        levels: [0.0, 0.25, 0.5, 0.75],
                                        selected: currentLevel,
                                        onSelect: { v in currentLevel = min(v, startLevel) }
                                    )
                                }
                            }
                        }
                        .padding(14)
                        .background(Color.appCard)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.appBorder, lineWidth: 0.5))

                        // Details
                        VStack(spacing: 6) {
                            bottleDetailRow(label: "Flaschengröße", value: "\(Int(bottleSize)) ml")
                            bottleDetailRow(label: "Start", value: "\(Int(startLevel * bottleSize)) ml (\(Int((startLevel * 100).rounded()))%)")
                            bottleDetailRow(label: "Jetzt", value: "\(Int(currentLevel * bottleSize)) ml (\(Int((currentLevel * 100).rounded()))%)")
                            bottleDetailRow(label: "Getrunken", value: "\(Int(consumedML)) ml")
                        }
                        .padding(14)
                        .background(Color.appCard)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.appBorder, lineWidth: 0.5))

                        // A bottle often goes over hours: when the first glass was poured.
                        StartTimePicker(startTime: $startTime)
                    }
                    .padding(16)
                }
            }
        }
    }

    private func bottleDetailRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.appCaption)
                .foregroundStyle(Color.appTextMuted)
            Spacer()
            Text(value)
                .scaledFont(size: 12, weight: .medium, design: .serif)
                .foregroundStyle(Color.appTextDim)
                .monospacedDigit()
        }
    }
}

// MARK: - Reusable level button row

private struct LevelButtons: View {
    let levels: [Double]
    let selected: Double
    let onSelect: (Double) -> Void

    private func label(_ v: Double) -> String {
        switch v {
        case 0.0: return "Leer"
        case 0.25: return "1/4"
        case 0.5: return "Halb"
        case 0.75: return "3/4"
        case 1.0: return "Voll"
        default: return "\(Int((v * 100).rounded()))%"
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(levels, id: \.self) { v in
                let active = abs(selected - v) < 0.03
                Button { onSelect(v) } label: {
                    Text(label(v))
                        .scaledFont(size: 11, weight: .medium)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(active ? Color.appAccent.opacity(0.18) : Color.appCard)
                        .foregroundStyle(active ? Color.appAccent : Color.appTextDim)
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(active ? Color.appAccent : Color.appBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
