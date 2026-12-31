import SwiftUI
import SwiftData

// MARK: - HomeWidgetEditor
//
// "Widgets anpassen": replaces the Home content while editing. Every section is
// one compact row in a native list in edit mode, so reordering (with
// auto-scroll and VoiceOver support) is the system's; the tile block is one row
// with a switch chip per tile. Switches write straight to the profile; the
// order is handed back and saved by DetailedHomeView on "Fertig".

struct HomeWidgetEditor: View {
    let profile: UserProfile?
    @Binding var order: [String]
    let onAppearance: () -> Void
    let onDone: () -> Void

    @Environment(\.modelContext) private var modelContext

    private var active: [WidgetType] { profile?.activeWidgets ?? WidgetType.allCases }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                SectionLabel(text: "WIDGETS ANPASSEN")
                Spacer()
                Button(action: onAppearance) {
                    Text("Darstellung")
                        .font(.appCaptionBold)
                        .foregroundStyle(Color.appText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.appCard)
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(Color.appBorder, lineWidth: 0.5))
                }
                .buttonStyle(.pressable)
                Button(action: onDone) {
                    Text("Fertig")
                        .font(.appCaptionBold)
                        .foregroundStyle(Color.appBackground)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.appAccent)
                        .clipShape(Capsule())
                }
                .buttonStyle(.pressable)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 4)

            List {
                Section {
                    ForEach(order, id: \.self) { id in
                        row(id)
                            .listRowBackground(Color.appCard)
                            .listRowSeparatorTint(Color.appBorder)
                    }
                    .onMove { order.move(fromOffsets: $0, toOffset: $1) }
                } footer: {
                    Text("Ziehen zum Sortieren. Ausgeschaltete Teile erscheinen nicht auf Home. Der Promillewert bleibt immer oben.")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextMuted)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .environment(\.editMode, .constant(.active))
        }
        .background(Color.appBackground)
    }

    @ViewBuilder
    private func row(_ id: String) -> some View {
        if id == DetailedHomeView.gridSectionID {
            VStack(alignment: .leading, spacing: 10) {
                label(icon: "square.grid.2x2.fill", name: "Info-Kacheln")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(DetailedHomeView.gridTiles, id: \.self) { tile in
                        tileChip(tile)
                    }
                }
            }
            .padding(.vertical, 4)
        } else if let type = WidgetType(rawValue: id) {
            Toggle(isOn: binding(for: type)) {
                label(icon: type.symbolName, name: type.localizedName)
            }
            .tint(Color.appAccent)
        }
    }

    private func label(icon: String, name: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.appAccent)
                .frame(width: 22)
            Text(name)
                .font(.appBody)
                .foregroundStyle(Color.appText)
        }
    }

    private func tileChip(_ tile: WidgetType) -> some View {
        let isOn = active.contains(tile)
        return Button {
            binding(for: tile).wrappedValue = !isOn
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isOn ? Color.appAccent : Color.appTextDim)
                Text(tile.localizedName)
                    .foregroundStyle(isOn ? Color.appText : Color.appTextDim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .font(.appCaption)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color.appBackground.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(isOn ? Color.appAccent : Color.appBorder, lineWidth: isOn ? 1 : 0.5)
            )
            .contentShape(Rectangle())
        }
        // Plain style: each chip is its own tap target inside the list row.
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityLabel("Kachel \(tile.localizedName)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func binding(for type: WidgetType) -> Binding<Bool> {
        Binding(
            get: { active.contains(type) },
            set: { on in
                guard let profile else { return }
                var list = profile.activeWidgets
                list.removeAll { $0 == type }
                if on { list.append(type) }
                profile.activeWidgets = list
                modelContext.saveLogged()
            }
        )
    }
}
