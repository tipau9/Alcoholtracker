import SwiftUI
import SwiftData

// Split out of QuickAddSheet.swift unchanged; only `private` on the
// top-level declarations other files need was dropped.

// MARK: - Sheet chrome

struct QAHandle: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 2.5)
            .fill(Color.appBorder)
            .frame(width: 36, height: 5)
            .padding(.top, 12)
            .padding(.bottom, 4)
    }
}

struct QAHeader: View {
    let title: String
    let onClose: () -> Void

    var body: some View {
        HStack {
            Text(title)
                .font(.appHeadline)
                .foregroundStyle(Color.appText)
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.appTextDim)
                    .frame(width: 32, height: 32)
                    .background(Color.appCard)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color.appBorder, lineWidth: 0.5))
            }
            .buttonStyle(.pressable)
        }
    }
}

struct QASearchBar: View {
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15))
                .foregroundStyle(Color.appTextDim)

            TextField("Drink suchen...", text: $text)
                .font(.appBody)
                .foregroundStyle(Color.appText)
                .autocorrectionDisabled()
                .focused($focused)

            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Color.appTextDim)
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.appBorder, lineWidth: 0.5)
        )
        // Make the whole pill (icon + text field + clear button) a single tap target.
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onTapGesture { focused = true }
    }
}

// MARK: - BAC contribution helper (shared by Favourites, Category, and Search sections)

// "+x ‰" (how much the drink raises the session's BAC peak) or the peak after
// it, per the setting. Hidden below 0,005 so water and the like show no badge.
private func bacContribution(for template: DrinkTemplate, session: BACProjectionInput?) -> Double? {
    guard let rise = session?.preview(volume: template.volume, abv: template.abv,
                                       category: template.category), rise > 0.005 else { return nil }
    return rise
}

// MARK: - Favourites Grid

struct QAFavouritesSection: View {
    @Environment(\.bacSession) private var bacSession
    let templates: [DrinkTemplate]
    let profile: UserProfile?
    let onAdd: (DrinkTemplate) -> Void
    let onLongPress: (DrinkTemplate) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "FAVORITEN")
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                spacing: 12
            ) {
                ForEach(templates) { t in
                    QADrinkCard(
                        template: t,
                        contribution: bacContribution(for: t, session: bacSession),
                        onAdd: { onAdd(t) },
                        onLongPress: { onLongPress(t) }
                    )
                }
            }
        }
    }

}

struct QADrinkCard: View {
    let template: DrinkTemplate
    let contribution: Double?
    let onAdd: () -> Void
    let onLongPress: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DrinkIconView(template: template, size: 22)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Color.appAccent)
                .frame(width: 44, height: 44)
                .background(Color.appAccent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 12))

            Text(template.name)
                .font(.appBodyBold)
                .foregroundStyle(Color.appText)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Text("\(Int(template.volume)) ml · \(String(format: "%.1f", locale: germanLocale, template.abv)) %")
                .font(.appMicro)
                .foregroundStyle(Color.appTextDim)

            if let c = contribution {
                QABACBadge(contribution: c)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.appBorder, lineWidth: 0.5)
        )
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .onTapGesture { onAdd() }
        .onLongPressGesture(minimumDuration: 0.5, perform: { onLongPress() })
    }
}

// MARK: - Category List

struct QACategorySection: View {
    @Environment(\.bacSession) private var bacSession
    let category: DrinkCategory
    let templates: [DrinkTemplate]
    let profile: UserProfile?
    let onAdd: (DrinkTemplate) -> Void
    let onLongPress: (DrinkTemplate) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: category.symbolName)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.appAccent)
                SectionLabel(text: category.localizedName.uppercased())
            }
            LazyVStack(spacing: 0) {
                ForEach(0..<templates.count, id: \.self) { idx in
                    let t = templates[idx]
                    QADrinkRow(
                        template: t,
                        contribution: bacContribution(for: t, session: bacSession),
                        onAdd: { onAdd(t) },
                        onLongPress: { onLongPress(t) }
                    )
                    if idx < templates.count - 1 {
                        Divider()
                            .background(Color.appBorder.opacity(0.5))
                            .padding(.leading, 62)
                    }
                }
            }
            .padding(.horizontal, 14)
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.appBorder, lineWidth: 0.5)
            )
        }
    }
}

struct QADrinkRow: View {
    let template: DrinkTemplate
    let contribution: Double?
    let onAdd: () -> Void
    let onLongPress: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            DrinkIconView(template: template, size: 15)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.appAccent)
                .frame(width: 34, height: 34)
                .background(Color.appAccent.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                Text(template.name)
                    .font(.appBody)
                    .foregroundStyle(Color.appText)
                    .lineLimit(1)
                Text("\(Int(template.volume)) ml · \(String(format: "%.1f", locale: germanLocale, template.abv)) %")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
            }

            Spacer()

            if let c = contribution {
                QABACBadge(contribution: c)
            }

            Image(systemName: "plus.circle")
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(Color.appAccent)
        }
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        .onTapGesture { onAdd() }
        .onLongPressGesture(minimumDuration: 0.5, perform: { onLongPress() })
    }
}

// MARK: - Search Results

struct QASearchResults: View {
    @Environment(\.bacSession) private var bacSession
    let templates: [DrinkTemplate]
    let query: String
    let profile: UserProfile?
    let onAdd: (DrinkTemplate) -> Void
    let onLongPress: (DrinkTemplate) -> Void
    let onCustom: () -> Void

    var body: some View {
        if templates.isEmpty {
            VStack(spacing: 20) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 40, weight: .ultraLight))
                    .foregroundStyle(Color.appTextDim)
                Text("Kein Ergebnis für \"\(query)\"")
                    .font(.appBody)
                    .foregroundStyle(Color.appTextDim)
                    .multilineTextAlignment(.center)
                Button("Als eigene Marke erfassen", action: onCustom)
                    .font(.appCaptionBold)
                    .foregroundStyle(Color.appAccent)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 48)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: "ERGEBNISSE")
                VStack(spacing: 0) {
                    ForEach(0..<templates.count, id: \.self) { idx in
                        let t = templates[idx]
                        QADrinkRow(
                            template: t,
                            contribution: bacContribution(for: t, session: bacSession),
                            onAdd: { onAdd(t) },
                            onLongPress: { onLongPress(t) }
                        )
                        if idx < templates.count - 1 {
                            Divider()
                                .background(Color.appBorder.opacity(0.5))
                                .padding(.leading, 62)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .background(Color.appCard)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(Color.appBorder, lineWidth: 0.5)
                )
            }
        }
    }
}

// MARK: - BAC Contribution Badge

struct QABACBadge: View {
    let contribution: Double

    private var tint: Color { contribution > 0.3 ? .statusOrange : .statusGreen }

    var body: some View {
        Text(BACProjectionInput.previewText(contribution))
            .font(.appMicro)
            .foregroundStyle(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(tint.opacity(0.15))
            .clipShape(Capsule())
    }
}

// MARK: - Bottom Bar (pinned): compact icon-chip row

struct QABottomBar: View {
    let onCustomBrand:  () -> Void
    let onQuickMix:     () -> Void
    let onMixCreator:   () -> Void
    let onBottleMode:   () -> Void
    var onSipCounter:   (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 0) {
            QAActionChip(icon: "waterbottle.fill", title: "Flasche",   action: onBottleMode)
            if let sipAction = onSipCounter {
                QAActionChip(icon: "hand.tap.fill",  title: "Schlucke", action: sipAction)
            }
            QAActionChip(icon: "drop.fill",          title: "Quick Mix", action: onQuickMix)
            QAActionChip(icon: "wineglass",          title: "Cocktail",  action: onMixCreator)
            QAActionChip(icon: "plus.circle.fill",   title: "Eigene",    action: onCustomBrand)
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 20)
        .background(Color.appBackground.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            LinearGradient(
                colors: [Color.appBackground.opacity(0), Color.appBackground],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 28)
            .offset(y: -28)
            .allowsHitTesting(false)
        }
    }
}

struct QAActionChip: View {
    let icon: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.appAccent)
                    .frame(width: 52, height: 46)
                    .background(Color.appCard)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(Color.appBorder, lineWidth: 0.5)
                    )
                Text(title)
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.pressable)
    }
}

// MARK: - Category Filter

struct QACategoryFilterBar: View {
    let categories: [DrinkCategory]
    @Binding var selected: DrinkCategory?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                QACategoryChip(icon: nil, label: "Alle", isSelected: selected == nil) {
                    selected = nil
                }
                ForEach(categories, id: \.self) { cat in
                    QACategoryChip(icon: cat.symbolName, label: cat.localizedName, isSelected: selected == cat) {
                        selected = selected == cat ? nil : cat
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

struct QACategoryChip: View {
    let icon: String?
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .medium))
                }
                Text(label)
                    .font(.appCaptionBold)
            }
            .foregroundStyle(isSelected ? Color.appBackground : Color.appTextDim)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isSelected ? Color.appAccent : Color.appCard)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(
                isSelected ? Color.appAccent : Color.appBorder,
                lineWidth: isSelected ? 1.0 : 0.5
            ))
        }
        .buttonStyle(.pressable)
    }
}
