import SwiftUI
import SwiftData
import UIKit

// Split out of CrewView.swift unchanged; only `private` on the
// top-level declarations other files need was dropped.

// MARK: - Swipe to delete row

struct SwipeToDeleteRow<Content: View>: View {
    let onDelete: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var offset: CGFloat = 0
    @State private var prevOffset: CGFloat = 0

    var body: some View {
        ZStack(alignment: .trailing) {
            Button(action: onDelete) {
                ZStack {
                    Color.statusRed
                    Image(systemName: "trash")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.trailing, 24)
                }
                .frame(minWidth: 80, maxWidth: 80, maxHeight: .infinity)
            }
            .buttonStyle(.plain)

            content()
                .background(Color.appCard)
                .offset(x: offset)
                .gesture(
                    DragGesture(minimumDistance: 20)
                        .onChanged { value in
                            guard abs(value.translation.width) > abs(value.translation.height) else { return }
                            let proposed = prevOffset + value.translation.width
                            offset = min(max(proposed, -80), 0)
                        }
                        .onEnded { value in
                            let proposed = prevOffset + value.translation.width
                            let shouldOpen = proposed < -40
                            prevOffset = shouldOpen ? -80 : 0
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                offset = prevOffset
                            }
                        }
                )
        }
        .clipped()
    }
}

// MARK: - Avatar

struct CRAvatar: View {
    let initial: String
    let status: BACStatus
    let size: CGFloat

    var body: some View {
        Text(initial)
            .font(.system(size: size * 0.38, weight: .semibold))
            .foregroundStyle(status == .sober ? Color.appText : status.color)
            .frame(width: size, height: size)
            .background(status.backgroundColor)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .strokeBorder(status.color.opacity(status == .sober ? 0.25 : 0.55), lineWidth: 1.5)
            )
    }
}

// MARK: - Care card

struct CareCard: View {
    let member: CrewMember

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {

            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(member.bacStatus.color)
                Text("Aufmerksamkeit nötig")
                    .font(.appCaptionBold)
                    .foregroundStyle(member.bacStatus.color)
                Spacer()
                Text("Höchster Risikowert")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextMuted)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 10)

            Divider().background(Color.appBorder.opacity(0.6))

            HStack(spacing: 14) {
                CRAvatar(initial: member.avatarInitial, status: member.bacStatus, size: 48)

                VStack(alignment: .leading, spacing: 4) {
                    Text(member.name)
                        .font(.appBodyBold)
                        .foregroundStyle(Color.appText)
                    StatusPill(status: member.bacStatus)
                    if let mins = member.bacUpdatedMinutesAgo {
                        Text(mins <= 0 ? "Gerade aktualisiert" : "Aktualisiert vor \(mins) min")
                            .font(.appCaption)
                            .foregroundStyle(Color.appTextDim)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 0) {
                    Text(String(format: "%.2f", locale: germanLocale, member.estimatedBAC))
                        .font(.system(size: 38, weight: .light, design: .serif))
                        .foregroundStyle(member.bacStatus.color)
                        .monospacedDigit()
                    Text("‰")
                        .font(.appBodyBold)
                        .foregroundStyle(member.bacStatus.color)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(member.bacStatus.backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(member.bacStatus.color.opacity(0.4), lineWidth: 1)
        )
    }
}

// MARK: - Sober buddy card

struct SoberBuddyCard: View {
    let member: CrewMember
    // Honors the user's Probezeit setting: a marked driver who is over the
    // legal limit is shown as "Darf nicht mehr fahren" instead of "Fahrbereit".
    let canDrive: Bool

    private var accent: Color { canDrive ? Color.statusGreen : Color.statusRed }

    var body: some View {
        HStack(spacing: 14) {
            CRAvatar(initial: member.avatarInitial, status: member.bacStatus, size: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(canDrive ? "Fahrbereit" : "Darf nicht mehr fahren")
                    .font(.appCaptionBold)
                    .foregroundStyle(accent)
                Text(member.name)
                    .font(.appBody)
                    .foregroundStyle(Color.appText)
            }

            Spacer()

            Image(systemName: canDrive ? "car.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(accent)
                .frame(width: 36, height: 36)
                .background(accent.opacity(0.1))
                .clipShape(Circle())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(accent.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(accent.opacity(0.28), lineWidth: 0.8)
        )
    }
}

// MARK: - Member row

struct CrewMemberRow: View {
    let member: CrewMember
    let mayDrive: Bool
    let onToggleHome: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            CRAvatar(initial: member.avatarInitial, status: member.bacStatus, size: 40)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(member.name)
                        .font(.appBody)
                        .foregroundStyle(member.isHome ? Color.appTextDim : Color.appText)

                    if !member.isMutual {
                        Text("Ausstehend")
                            .scaledFont(size: 10, weight: .semibold)
                            .foregroundStyle(Color.statusOrange)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.statusOrange.opacity(0.15))
                            .clipShape(Capsule())
                    }
                }

                HStack(spacing: 6) {
                    if !member.isMutual {
                        Text("Noch nicht zurückgeaddet · SOS inaktiv")
                            .font(.appCaption)
                            .foregroundStyle(Color.statusOrange)
                    } else if member.isSoberBuddy && !member.isHome {
                        Text(mayDrive ? "Fahrbereit" : "Darf nicht mehr fahren")
                            .font(.appCaption)
                            .foregroundStyle(mayDrive ? Color.statusGreen : Color.statusRed)
                    } else if member.isHome {
                        Text("Zuhause angekommen")
                            .font(.appCaption)
                            .foregroundStyle(Color.appTextDim)
                    } else if member.hasLiveData {
                        Text(member.estimatedBAC.permilleString)
                            .font(.appCaption)
                            .foregroundStyle(member.bacStatus.color)
                            .monospacedDigit()
                        if let mins = member.bacUpdatedMinutesAgo {
                            Text(formattedTimeSinceUpdate(minutes: mins))
                                .font(.appCaption)
                                .foregroundStyle(Color.appTextMuted)
                        }
                    } else {
                        Text("Keine Live-Daten")
                            .font(.appCaption)
                            .foregroundStyle(Color.appTextMuted)
                    }
                }
            }

            Spacer()

            Button(action: onToggleHome) {
                Image(systemName: member.isHome ? "house.fill" : "house")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(member.isHome ? Color.statusGreen : Color.appTextDim)
                    .frame(width: 34, height: 34)
                    .background(member.isHome ? Color.statusGreen.opacity(0.12) : Color.appBackground)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func formattedTimeSinceUpdate(minutes: Int) -> String {
        if minutes <= 0 {
            return "Stand jetzt"
        } else if minutes < 60 {
            return "Stand vor \(minutes) min"
        } else if minutes < 1440 { // Bis zu 24 Stunden
            let hours = minutes / 60
            let remainingMins = minutes % 60
            let hourStr = hours == 1 ? "Stunde" : "Stunden"
            
            if remainingMins == 0 {
                return "Stand vor \(hours) \(hourStr)"
            } else {
                return String(format: "Stand vor %d:%02d %@", hours, remainingMins, hourStr)
            }
        } else { // Ab 24 Stunden
            let days = minutes / 1440
            let remainingHours = (minutes % 1440) / 60
            let dayStr = days == 1 ? "1 Tag" : "\(days) Tagen"
            
            if remainingHours == 0 {
                return "Stand vor \(dayStr)"
            } else {
                let hourStr = remainingHours == 1 ? "1 Stunde" : "\(remainingHours) Stunden"
                return "Stand vor \(dayStr) und \(hourStr)"
            }
        }
    }
}

// MARK: - SOS bar

struct SOSBar: View {
    let isActive: Bool
    let onSOS: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onSOS) {
                HStack(spacing: 10) {
                    Image(systemName: isActive ? "checkmark.shield.fill" : "sos")
                        .font(.system(size: 16, weight: .semibold))
                    Text(isActive ? "SOS aktiv. Tippen zum Beenden" : "SOS senden")
                        .font(.appBodyBold)
                }
                .foregroundStyle(isActive ? Color.statusGreen : Color.appBackground)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    isActive
                        ? Color.statusGreen.opacity(0.15)
                        : Color.statusRed
                )
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .strokeBorder(
                            isActive ? Color.statusGreen : Color.clear,
                            lineWidth: 1.5
                        )
                )
            }
            .buttonStyle(.plain)
            .animation(.appSnappy, value: isActive)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color.appBackground.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            LinearGradient(
                colors: [Color.appBackground.opacity(0), Color.appBackground],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 24)
            .offset(y: -24)
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Preview

#Preview {
    let controller = PersistenceController.preview
    let supabase = SupabaseService()
    return CrewView()
        .modelContainer(controller.container)
        .environment(supabase)
        .environment(JamService(supabase: supabase))
        .preferredColorScheme(.dark)
}
