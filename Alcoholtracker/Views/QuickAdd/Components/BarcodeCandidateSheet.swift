import SwiftUI
import SwiftData

// Split out of QuickAddSheet.swift unchanged; only `private` on the
// top-level declarations other files need was dropped.

// MARK: - BarcodeCandidateSheet (B8)

struct BarcodeCandidateSheet: View {
    let candidate: DrinkTemplateCandidate
    let profile: UserProfile?
    let onConfirm: (String, Double, Double, DrinkCategory) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var volumeText: String
    @State private var abvText: String
    @State private var category: DrinkCategory

    init(candidate: DrinkTemplateCandidate, profile: UserProfile?, onConfirm: @escaping (String, Double, Double, DrinkCategory) -> Void) {
        self.candidate = candidate
        self.profile = profile
        self.onConfirm = onConfirm
        _name = State(initialValue: candidate.name)
        _volumeText = State(initialValue: "\(Int(candidate.volume))")
        _abvText = State(initialValue: String(format: "%.1f", locale: germanLocale, candidate.abv))
        _category = State(initialValue: candidate.category)
    }

    private var volume: Double { Double(volumeText.replacingOccurrences(of: ",", with: ".")) ?? 0 }
    private var abv: Double { Double(abvText.replacingOccurrences(of: ",", with: ".")) ?? 0 }
    private var isValid: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && volume > 0 && abv >= 0 }
    private var sourceColor: Color {
        candidate.foundInDatabase ? Color.statusGreen : Color.appAccent
    }
    private var sourceMessage: String {
        if !candidate.foundInDatabase {
            return "Nicht in der Datenbank. Trag die Werte ein, dann lernt die App diesen Barcode."
        }
        let suffix = candidate.adjustedBySanitizer ? " · Werte plausibilisiert" : ""
        return "\(candidate.source.label)\(suffix)"
    }

    @Environment(\.bacSession) private var bacSession

    // Peak after this drink or how much it adds, per the setting.
    private var bacPreview: Double? {
        bacSession?.preview(volume: volume, abv: abv, category: category)
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                QAHandle()
                QAHeader(title: candidate.foundInDatabase ? "Gescannter Drink" : "Neues Produkt") { dismiss() }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 16)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        HStack(spacing: 8) {
                            Image(systemName: candidate.foundInDatabase ? "barcode.viewfinder" : "plus.viewfinder")
                                .font(.system(size: 13))
                                .foregroundStyle(sourceColor)
                            Text(sourceMessage)
                                .font(.appCaption)
                                .foregroundStyle(candidate.foundInDatabase ? sourceColor : Color.appTextDim)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        QAFormField(label: "NAME", placeholder: "Produktname", text: $name, suffix: nil, isNumeric: false)
                        BCCategoryRow(category: $category)
                        HStack(spacing: 12) {
                            QAFormField(label: "MENGE", placeholder: "330", text: $volumeText, suffix: "ml", isNumeric: true)
                            QAFormField(label: "ALKOHOL", placeholder: "5,0", text: $abvText, suffix: "%", isNumeric: true)
                        }
                        if let bac = bacPreview {
                            QABACPreviewRow(contribution: bac)
                        }
                        PrimaryButton(title: "Hinzufügen", icon: "plus", isDisabled: !isValid) {
                            onConfirm(name.trimmingCharacters(in: .whitespaces), volume, abv, category)
                        }
                        .padding(.top, 8)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 48)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
    }
}
