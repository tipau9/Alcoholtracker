import SwiftUI
import SwiftData

// MARK: - Custom Brand Sheet
//
// A product that is in no list: name, category, package size and ABV. Like a
// scanned product, how much is drunk (and since when) is chosen afterwards in
// the amount sheet.

struct CustomBrandSheet: View {

    let onSave: (String, Double, Double, DrinkCategory) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var volumeText = "330"
    @State private var abvText = "5,0"
    @State private var category: DrinkCategory = .beer

    /// `initialName`: the search text when "Als eigene Marke erfassen" was tapped.
    init(initialName: String, onSave: @escaping (String, Double, Double, DrinkCategory) -> Void) {
        self.onSave = onSave
        _name = State(initialValue: initialName)
    }

    private var volume: Double {
        Double(volumeText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }
    private var abv: Double {
        Double(abvText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && volume > 0 && abv > 0 && abv <= 96
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                QAHandle()

                QAHeader(title: "Eigene Marke") { dismiss() }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 16)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        QAFormField(
                            label: "NAME",
                            placeholder: "z.B. Pilsner Urquell",
                            text: $name,
                            suffix: nil,
                            isNumeric: false
                        )

                        BCCategoryRow(category: $category)

                        HStack(spacing: 12) {
                            QAFormField(
                                label: "PACKUNG",
                                placeholder: "330",
                                text: $volumeText,
                                suffix: "ml",
                                isNumeric: true
                            )
                            QAFormField(
                                label: "ALKOHOL",
                                placeholder: "5,0",
                                text: $abvText,
                                suffix: "%",
                                isNumeric: true
                            )
                        }

                        Text("Inhalt der ganzen Flasche oder Dose. Wie viel du trinkst, wählst du gleich danach.")
                            .font(.appMicro)
                            .foregroundStyle(Color.appTextMuted)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        PrimaryButton(
                            title: "Weiter",
                            icon: "arrow.right",
                            isDisabled: !isValid
                        ) {
                            onSave(
                                name.trimmingCharacters(in: .whitespaces),
                                volume, abv, category
                            )
                            dismiss()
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

// MARK: - Form Field

struct QAFormField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    let suffix: String?
    var isNumeric: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(text: label)
            HStack(spacing: 8) {
                TextField(placeholder, text: $text)
                    .keyboardType(isNumeric ? .decimalPad : .default)
                    .font(.appBody)
                    .foregroundStyle(Color.appText)
                    .autocorrectionDisabled()
                if let suffix {
                    Text(suffix)
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextMuted)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.appBorder, lineWidth: 0.5)
            )
        }
    }
}

// MARK: - Category picker row (barcode candidate, own brand)

struct BCCategoryRow: View {
    @Binding var category: DrinkCategory

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(text: "KATEGORIE")
            Menu {
                Picker("Kategorie", selection: $category) {
                    ForEach(DrinkCategory.allCases, id: \.self) { c in
                        Label(c.localizedName, systemImage: c.symbolName).tag(c)
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: category.symbolName)
                        .font(.system(size: 14))
                        .foregroundStyle(Color.appAccent)
                    Text(category.localizedName)
                        .font(.appBody)
                        .foregroundStyle(Color.appText)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.appTextDim)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(Color.appCard)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.appBorder, lineWidth: 0.5)
                )
            }
        }
    }
}
