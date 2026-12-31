import SwiftUI
import SwiftData
import Charts
import UIKit

// Split out of HomeView.swift unchanged; only `private` on the top-level
// types was dropped so the files can see each other.

// MARK: - Top Bar

struct HomeTopBar: View {
    let profile: UserProfile?
    let onReset: () -> Void
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            SectionLabel(text: "AKTUELL")
            Spacer()
            circleButton(icon: "arrow.counterclockwise", label: "Heutige Drinks zurücksetzen", action: onReset)
            circleButton(icon: "slider.horizontal.3", label: "Widgets anpassen", action: onEdit)
        }
    }

    private func circleButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.appTextDim)
                .frame(width: 34, height: 34)
                .background(Color.appCard)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(Color.appBorder, lineWidth: 0.5))
                // 44 pt touch target around the 34 pt circle.
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Freunde Alert Banner

struct CrewAlertBanner: View {
    let members: [CrewMember]

    private var label: String {
        if members.count == 1 {
            return "\(members[0].name) braucht vielleicht Aufmerksamkeit."
        }
        return "\(members.count) Personen brauchen vielleicht Aufmerksamkeit."
    }

    var body: some View {
        // The chevron promises a destination: the Freunde tab.
        Button {
            NotificationCenter.default.post(name: .openMainTab, object: "crew")
        } label: {
            bannerContent
        }
        .buttonStyle(.pressable)
        .accessibilityHint("Öffnet Freunde")
    }

    private var bannerContent: some View {
        HStack(spacing: 12) {
            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.statusOrange)

            Text(label)
                .font(.appCaption)
                .foregroundStyle(Color.appText)

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.appTextDim)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.statusOrange.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.statusOrange.opacity(0.3), lineWidth: 0.5)
        )
    }
}
