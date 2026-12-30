import SwiftUI
import SwiftData
import UIKit

// Split out of CrewView.swift unchanged; only `private` on the
// top-level declarations other files need was dropped.

// MARK: - Sync task key

// Combined identity for the friend-sync .task: a change in either field tears
// down the running loop and starts a fresh one (or none, when not active).
struct SyncTaskKey: Equatable {
    let signedIn: Bool
    let active: Bool
}

// MARK: - Auth banner

struct CRAuthBanner: View {
    let onSignIn: () -> Void

    var body: some View {
        Button(action: onSignIn) {
            HStack(spacing: 10) {
                Image(systemName: "person.crop.circle.badge.plus")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.appAccent)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Live-BAC aktivieren")
                        .font(.appCaptionBold)
                        .foregroundStyle(Color.appText)
                    Text("Anmelden um BAC-Daten mit Freunden zu teilen")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextDim)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.appTextDim)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.appAccent.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.appAccent.opacity(0.25), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Top bar

struct CRTopBar: View {
    let memberCount: Int
    let onAdd: () -> Void
    let onJam: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Text("Freunde")
                .font(.appHeadline)
                .foregroundStyle(Color.appText)
            Spacer()
            if memberCount > 0 {
                Text("\(memberCount) \(memberCount == 1 ? "Person" : "Personen")")
                    .font(.appCaption)
                    .foregroundStyle(Color.appTextDim)
            }
            Button(action: onJam) {
                Image(systemName: "waveform")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.appAccent)
                    .frame(width: 32, height: 32)
                    .background(Color.appAccent.opacity(0.12))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(.leading, 12)
            Button(action: onAdd) {
                Image(systemName: "person.badge.plus")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.appAccent)
                    .frame(width: 32, height: 32)
                    .background(Color.appAccent.opacity(0.12))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(.leading, 8)
        }
    }
}

// MARK: - My code card

struct MyCodeCard: View {
    let code: String
    // False while signed out: the code only exists locally then and friends
    // cannot use it for live BAC until the user signs in.
    let isLive: Bool

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "person.text.rectangle.fill")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Color.appAccent)
                .frame(width: 44, height: 44)
                .background(Color.appAccent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 4) {
                Text("Mein Code")
                    .font(.appCaption)
                    .foregroundStyle(Color.appTextDim)
                Text(code.isEmpty ? "······" : code)
                    .font(.system(.title3, design: .monospaced, weight: .bold))
                    .foregroundStyle(Color.appText)
                    .tracking(4)
                if !isLive {
                    Text("Wird mit Anmeldung für Live-BAC aktiviert")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextMuted)
                }
            }

            Spacer()

            ShareLink(item: "Mein Freundes-Code für promille.: \(code)") {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.appAccent)
                    .frame(width: 36, height: 36)
                    .background(Color.appAccent.opacity(0.12))
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color.appAccent.opacity(0.3), lineWidth: 0.5))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.appBorder, lineWidth: 0.5)
        )
    }
}

// MARK: - Active jam banner

// Shown above the friend code when the user is in a jam, so the jam is reachable
// with one tap instead of via the small waveform icon in the top bar.
struct ActiveJamBanner: View {
    let jam: Jam
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                Image(systemName: "waveform")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.appAccent)
                    .frame(width: 44, height: 44)
                    .background(Color.appAccent.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.statusGreen)
                            .frame(width: 6, height: 6)
                        Text("Aktiver Jam")
                            .font(.appCaptionBold)
                            .foregroundStyle(Color.statusGreen)
                    }
                    Text("\(max(1, jam.participants.count)) Teilnehmer · Tippen zum Öffnen")
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.appTextMuted)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.appAccent.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.appAccent.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Friend SOS banner

// Shown at the very top when one or more friends have an active SOS.
struct FriendSOSBanner: View {
    let members: [CrewMember]
    let onTap: (CrewMember) -> Void

    var body: some View {
        VStack(spacing: 8) {
            ForEach(members) { member in
                Button { onTap(member) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "sos")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(Color.statusRed)
                            .clipShape(Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(member.name) hat SOS ausgelöst")
                                .font(.appBodyBold)
                                .foregroundStyle(Color.statusRed)
                            Text("Tippen, um das Profil zu öffnen")
                                .font(.appCaption)
                                .foregroundStyle(Color.appTextDim)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.statusRed.opacity(0.7))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color.statusRed.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(Color.statusRed.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Friend jam banner

// Lets the user jump straight into a friend's jam from the Friends tab, without
// opening the jam lobby first.
struct FriendJamBanner: View {
    let jam: Jam
    let isJoining: Bool
    let onJoin: () -> Void

    var body: some View {
        Button(action: onJoin) {
            HStack(spacing: 14) {
                Image(systemName: "person.2.wave.2.fill")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Color.appAccent)
                    .frame(width: 44, height: 44)
                    .background(Color.appAccent.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 3) {
                    Text("\(jam.hostName) jammt gerade")
                        .font(.appBodyBold)
                        .foregroundStyle(Color.appText)
                    Text("Jam von Freunden · Tippen zum Beitreten")
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                }

                Spacer()

                if isJoining {
                    ProgressView().tint(Color.appAccent)
                } else {
                    Text("Beitreten")
                        .font(.appCaptionBold)
                        .foregroundStyle(Color.appAccent)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.appAccent.opacity(0.12))
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(Color.appAccent.opacity(0.3), lineWidth: 0.5))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.appAccent.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.appAccent.opacity(0.25), lineWidth: 0.8)
            )
        }
        .buttonStyle(.plain)
        .disabled(isJoining)
    }
}
