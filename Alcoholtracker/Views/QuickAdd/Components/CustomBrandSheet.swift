import SwiftUI
import SwiftData

// Split out of QuickAddSheet.swift unchanged; only `private` on the
// top-level declarations other files need was dropped.

// MARK: - Custom Brand Sheet

struct CustomBrandSheet: View {

    let profile: UserProfile?
    let onSave: (String, Double, Double) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var volumeText = "330"
    @State private var abvText = "5,0"

    private var volume: Double {
        Double(volumeText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }
    private var abv: Double {
        Double(abvText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && volume > 0 && abv > 0 && abv <= 96
    }

    @Environment(\.bacSession) private var bacSession

    // Peak after this drink or how much it adds, per the setting.
    private var bacPreview: Double? {
        bacSession?.preview(volume: volume, abv: abv, category: .other)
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

                        HStack(spacing: 12) {
                            QAFormField(
                                label: "MENGE",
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

                        if let bac = bacPreview {
                            QABACPreviewRow(contribution: bac)
                        }

                        PrimaryButton(
                            title: "Hinzufügen",
                            icon: "plus",
                            isDisabled: !isValid
                        ) {
                            onSave(
                                name.trimmingCharacters(in: .whitespaces),
                                volume, abv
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

// MARK: - BAC Preview Row

struct QABACPreviewRow: View {
    let contribution: Double

    var body: some View {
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

            Text(BACProjectionInput.previewText(contribution))
                .font(.appCaptionBold)
                .foregroundStyle(Color.statusOrange)
        }
        .padding(14)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.appBorder, lineWidth: 0.5)
        )
    }
}

// MARK: - Category picker row (barcode candidate)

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
