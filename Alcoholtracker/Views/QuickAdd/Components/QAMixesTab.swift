import SwiftUI
import SwiftData

// Split out of QuickAddSheet.swift unchanged; only `private` on the
// top-level declarations other files need was dropped.

// MARK: - Tab Picker

struct QATabPicker: View {
    @Binding var active: QATab

    var body: some View {
        HStack(spacing: 0) {
            tabButton("Getränke", tab: .drinks)
            tabButton("Mische",   tab: .mixes)
        }
        .padding(3)
        .background(Color.appCard)
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(Color.appBorder, lineWidth: 0.5))
        .animation(.appSnappy, value: active)
    }

    private func tabButton(_ label: String, tab: QATab) -> some View {
        Button { active = tab } label: {
            Text(label)
                .font(.appCaptionBold)
                .foregroundStyle(active == tab ? Color.appBackground : Color.appTextDim)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(active == tab ? Color.appAccent : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.pressable)
    }
}

// MARK: - Mixes Tab

struct QAMixesTab: View {
    let savedMixes: [CustomMix]
    let profile: UserProfile?
    let onAdd: (Drink) -> Void

    @Environment(\.modelContext) private var context
    @Environment(SupabaseService.self) private var supabase

    @State private var communityMixes: [CommunityMixRow] = []
    @State private var loading = true
    @State private var loadFailed = false
    @State private var adoptedIDs: Set<UUID> = []
    @State private var mixToDelete: CustomMix?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {

                if !savedMixes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "MEINE MISCHE")
                            .padding(.horizontal, 16)
                        VStack(spacing: 0) {
                            ForEach(Array(savedMixes.enumerated()), id: \.element.id) { i, mix in
                                QAMySavedMixRow(mix: mix) {
                                    onAdd(mix.asDrink())
                                } onDelete: {
                                    mixToDelete = mix
                                }
                                if i < savedMixes.count - 1 {
                                    Divider()
                                        .background(Color.appBorder.opacity(0.5))
                                        .padding(.leading, 62)
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .background(Color.appCard)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.appBorder, lineWidth: 0.5))
                        .padding(.horizontal, 16)
                    }
                    .padding(.top, 20)
                }

                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "COMMUNITY")
                        .padding(.horizontal, 16)

                    if loading {
                        HStack { Spacer(); ProgressView().tint(Color.appAccent); Spacer() }
                            .padding(.vertical, 32)
                    } else if loadFailed {
                        VStack(spacing: 10) {
                            Image(systemName: "wifi.slash")
                                .font(.system(size: 28, weight: .light))
                                .foregroundStyle(Color.appTextMuted)
                            Text("Community-Mische konnten nicht geladen werden. Bist du online?")
                                .font(.appCaption)
                                .foregroundStyle(Color.appTextDim)
                                .multilineTextAlignment(.center)
                            Button("Nochmal versuchen") { Task { await load() } }
                                .font(.appCaptionBold)
                                .foregroundStyle(Color.appAccent)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                        .padding(.horizontal, 24)
                    } else if communityMixes.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "wineglass")
                                .font(.system(size: 32, weight: .ultraLight))
                                .foregroundStyle(Color.appTextMuted)
                            Text("Keine Community-Mische verfügbar.")
                                .font(.appCaption)
                                .foregroundStyle(Color.appTextDim)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(communityMixes) { row in
                                QACommunityMixRow(
                                    row: row,
                                    isAdopted: adoptedIDs.contains(row.id) || isSaved(row.name),
                                    onAdopt: { adoptMix(row) }
                                )
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.top, 20)

                Color.clear.frame(height: 40)
            }
        }
        .task { await load() }
        .confirmationDialog(
            "Mix löschen?",
            isPresented: Binding(get: { mixToDelete != nil }, set: { if !$0 { mixToDelete = nil } }),
            titleVisibility: .visible,
            presenting: mixToDelete
        ) { mix in
            Button("Löschen", role: .destructive) { delete(mix) }
            Button("Abbrechen", role: .cancel) {}
        } message: { mix in
            Text("\(mix.name) verschwindet aus deinen Mischen und aus der Suche.")
        }
    }

    private func load() async {
        loading = true
        do {
            communityMixes = try await supabase.fetchCommunityMixes()
            loadFailed = false
        } catch {
            loadFailed = true
        }
        loading = false
    }

    // Saved under the same name already: adopting it again would only duplicate it.
    private func isSaved(_ name: String) -> Bool {
        savedMixes.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    private func adoptMix(_ row: CommunityMixRow) {
        guard !isSaved(row.name) else { return }
        let mix = CustomMix(name: row.name, ingredients: row.ingredients)
        context.insert(mix)
        context.insert(mix.asTemplate())
        context.saveLogged()
        adoptedIDs.insert(row.id)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    // A mix also lives on as the DrinkTemplate asTemplate() made for search and
    // favourites; it goes with the last mix of that name.
    private func delete(_ mix: CustomMix) {
        let name = mix.name
        let volume = mix.totalVolume
        let twinLeft = savedMixes.contains {
            $0.id != mix.id && $0.name == name && abs($0.totalVolume - volume) < 0.5
        }
        if !twinLeft {
            let descriptor = FetchDescriptor<DrinkTemplate>(
                predicate: #Predicate { $0.isCustom == true && $0.name == name }
            )
            let templates = (try? context.fetch(descriptor)) ?? []
            for template in templates where template.category == .cocktail && abs(template.volume - volume) < 0.5 {
                context.delete(template)
            }
        }
        context.delete(mix)
        context.saveLogged()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
}

struct QAMySavedMixRow: View {
    let mix: CustomMix
    let onDrink: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "wineglass.fill")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.appAccent)
                .frame(width: 34, height: 34)
                .background(Color.appAccent.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                Text(mix.name)
                    .font(.appBody)
                    .foregroundStyle(Color.appText)
                    .lineLimit(1)
                Text("\(Int(mix.totalVolume)) ml · \(String(format: "%.1f", locale: germanLocale, mix.totalAbv)) %")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
            }

            Spacer()

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.statusRed)
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("\(mix.name) löschen")

            Button(action: onDrink) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 18, weight: .light))
                    .foregroundStyle(Color.appAccent)
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("\(mix.name) hinzufügen")
        }
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        // The whole row adds, like a drink row; the two buttons keep their own taps.
        .onTapGesture(perform: onDrink)
    }
}

struct QACommunityMixRow: View {
    let row: CommunityMixRow
    let isAdopted: Bool
    let onAdopt: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "wineglass.fill")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.appAccent)
                .frame(width: 38, height: 38)
                .background(Color.appAccent.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                Text(row.name)
                    .font(.appBody)
                    .foregroundStyle(Color.appText)
                    .lineLimit(1)
                Text("\(row.ingredients.count) Zutaten · \(Int(row.totalVolume)) ml · \(String(format: "%.1f", locale: germanLocale, row.totalAbv)) %")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
            }

            Spacer()

            if isAdopted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Color.statusGreen)
                    .accessibilityLabel("Übernommen")
            } else {
                Button(action: onAdopt) {
                    Text("Übernehmen")
                        .font(.appCaptionBold)
                        .foregroundStyle(Color.appAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.appAccent.opacity(0.12))
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(Color.appAccent.opacity(0.3), lineWidth: 0.5))
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.appBorder, lineWidth: 0.5))
    }
}

// MARK: - Scroll Offset Preference Key
struct QAScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
