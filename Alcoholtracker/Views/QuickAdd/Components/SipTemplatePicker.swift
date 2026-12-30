import SwiftUI
import SwiftData

// Split out of QuickAddSheet.swift unchanged; only `private` on the
// top-level declarations other files need was dropped.

// MARK: - SipTemplatePicker (used by showSipPicker sheet)

struct SipTemplatePicker: View {
    let allTemplates: [DrinkTemplate]
    let onSelect: (DrinkTemplate) -> Void
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    private var results: [DrinkTemplate] {
        if query.isEmpty { return Array(allTemplates.prefix(50)) }
        return Array(allTemplates.lazy.filter { $0.name.localizedStandardContains(query) }.prefix(30))
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Text("Schluck-Zahler starten")
                        .font(.appBodyBold)
                        .foregroundStyle(Color.appText)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.appTextDim)
                            .frame(width: 30, height: 30).background(Color.appCard).clipShape(Circle())
                            .overlay(Circle().strokeBorder(Color.appBorder, lineWidth: 0.5))
                    }.buttonStyle(.pressable)
                }
                .padding(.horizontal, 20).padding(.vertical, 14)

                HStack {
                    Image(systemName: "magnifyingglass").font(.system(size: 14)).foregroundStyle(Color.appTextDim)
                    TextField("Getränk suchen...", text: $query).font(.appBody).foregroundStyle(Color.appText)
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(Color.appCard).clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.appBorder, lineWidth: 0.5))
                .padding(.horizontal, 16).padding(.bottom, 8)

                Divider().background(Color.appBorder)

                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(results) { t in
                            Button { onSelect(t) } label: {
                                HStack(spacing: 12) {
                                    DrinkIconView(template: t, size: 15).font(.system(size: 15))
                                        .foregroundStyle(Color.appAccent).frame(width: 34, height: 34)
                                        .background(Color.appAccent.opacity(0.1))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(t.name).font(.appBody).foregroundStyle(Color.appText).lineLimit(1)
                                        Text("\(t.abv.deFormatted(1))% vol").font(.appCaption).foregroundStyle(Color.appTextDim)
                                    }
                                    Spacer()
                                    Image(systemName: "hand.tap.fill").font(.system(size: 12)).foregroundStyle(Color.appAccent)
                                }
                                .padding(.horizontal, 16).padding(.vertical, 11)
                            }.buttonStyle(.pressable)
                            Divider().background(Color.appBorder).padding(.leading, 62)
                        }
                    }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
    }
}
