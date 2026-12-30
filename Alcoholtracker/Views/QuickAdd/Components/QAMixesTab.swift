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
    @State private var adoptedIDs: Set<UUID> = []
    @State private var upvotedIDs: Set<UUID> = []
    @State private var hiddenIDs: Set<UUID> = []

    private var visibleCommunity: [CommunityMixRow] {
        communityMixes.filter { !hiddenIDs.contains($0.id) }
    }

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
                                    context.delete(mix)
                                    context.saveLogged()
                                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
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
                    } else if visibleCommunity.isEmpty {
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
                            ForEach(visibleCommunity) { row in
                                QACommunityMixRow(
                                    row: row,
                                    isAdopted: adoptedIDs.contains(row.id),
                                    isUpvoted: upvotedIDs.contains(row.id),
                                    onAdopt: { adoptMix(row) },
                                    onUpvote: { toggleUpvote(row.id) },
                                    onDownvote: {
                                        hiddenIDs.insert(row.id)
                                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    }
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
        .task {
            communityMixes = (try? await supabase.fetchCommunityMixes()) ?? []
            loading = false
        }
    }

    private func adoptMix(_ row: CommunityMixRow) {
        let mix = CustomMix(name: row.name, ingredients: row.ingredients)
        context.insert(mix)
        context.insert(mix.asTemplate())
        context.saveLogged()
        adoptedIDs.insert(row.id)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func toggleUpvote(_ id: UUID) {
        if upvotedIDs.contains(id) {
            upvotedIDs.remove(id)
        } else {
            upvotedIDs.insert(id)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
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

            Button(action: onDrink) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 18, weight: .light))
                    .foregroundStyle(Color.appAccent)
            }
            .buttonStyle(.pressable)
        }
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}

struct QACommunityMixRow: View {
    let row: CommunityMixRow
    let isAdopted: Bool
    let isUpvoted: Bool
    let onAdopt: () -> Void
    let onUpvote: () -> Void
    let onDownvote: () -> Void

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

            Button(action: onDownvote) {
                Image(systemName: "hand.thumbsdown")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.appTextDim)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.pressable)

            Button(action: onUpvote) {
                Image(systemName: isUpvoted ? "hand.thumbsup.fill" : "hand.thumbsup")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isUpvoted ? Color.appAccent : Color.appTextDim)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.pressable)

            if isAdopted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Color.statusGreen)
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

// MARK: - Preview

#Preview("QuickAdd") {
    let controller = PersistenceController.preview
    let profile = try? controller.container.mainContext.fetch(
        FetchDescriptor<UserProfile>()
    ).first
    return QuickAddSheet(profile: profile) { _ in }
        .modelContainer(controller.container)
        .preferredColorScheme(.dark)
}

#Preview("Eigene Marke") {
    let controller = PersistenceController.preview
    let profile = try? controller.container.mainContext.fetch(
        FetchDescriptor<UserProfile>()
    ).first
    return CustomBrandSheet(profile: profile) { _, _, _ in }
        .modelContainer(controller.container)
        .preferredColorScheme(.dark)
}

// MARK: - Scroll Offset Preference Key
struct QAScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
