import SwiftUI
import SwiftData
import UIKit

// MARK: - CrewView

struct CrewView: View {

    @Environment(\.modelContext) private var context
    @Query private var allMembers: [CrewMember]
    @Query private var profiles: [UserProfile]
    @Query(sort: [SortDescriptor(\PhotoMemory.timestamp, order: .reverse)]) private var memories: [PhotoMemory]
    @State private var showAddFriend = false
    @State private var showJam = false
    @State private var showCapture = false
    @State private var selectedMemory: PhotoMemory?
    @Environment(SupabaseService.self) private var supabase
    @Environment(JamService.self) private var jamService
    @Environment(\.scenePhase) private var scenePhase
    @State private var showAuth = false
    @State private var myFriendCode: String = ""
    @State private var showSOSInfo = false
    @State private var showSOSFailed = false
    @State private var memberToDelete: CrewMember?
    @State private var profileMember: CrewMember?
    // My app-wide SOS (independent of jams), mirrored from the server profile.
    @State private var myFriendSOS = false
    @State private var joiningJamID: UUID?

    // MARK: Derived state

    private var profile: UserProfile? { profiles.first }

    // Whether a driver-marked member counts as ready to drive, honoring THAT
    // friend's own Probezeit setting (0,0 ‰) versus the standard 0,5 ‰ limit.
    // It uses the friend's limit, not yours, since you cannot know theirs
    // otherwise; it is synced from their profile via the BAC poll.
    private func mayDrive(_ member: CrewMember) -> Bool {
        member.isProbationaryDriver ? member.estimatedBAC <= 0.005 : member.estimatedBAC < 0.5
    }

    private var active: [CrewMember] {
        allMembers.filter { !$0.isHome }
    }
    private var atHome: [CrewMember] {
        allMembers.filter { $0.isHome }
    }
    private var soberBuddy: CrewMember? {
        allMembers.first { $0.isSoberBuddy && !$0.isHome }
    }
    private var needsAttention: [CrewMember] {
        allMembers
            .filter { !$0.isHome && $0.careScore >= 40 }
            .sorted { $0.careScore > $1.careScore }
    }
    private var friendsWithSOS: [CrewMember] {
        allMembers.filter { $0.sosActive }
    }

    // MARK: Body

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                CRTopBar(memberCount: allMembers.count, onAdd: { showAddFriend = true }, onJam: { showJam = true })
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                Divider().background(Color.appBorder)

                if !supabase.isSignedIn {
                    CRAuthBanner { showAuth = true }
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                }

                if allMembers.isEmpty {
                    emptyState
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 20) {
                            if !friendsWithSOS.isEmpty {
                                FriendSOSBanner(members: friendsWithSOS) { profileMember = $0 }
                            }

                            if let jam = jamService.currentJam {
                                ActiveJamBanner(jam: jam) { showJam = true }
                            } else {
                                ForEach(jamService.availableJamsFromFriends) { jam in
                                    FriendJamBanner(
                                        jam: jam,
                                        isJoining: joiningJamID == jam.id
                                    ) { joinFriendJam(jam) }
                                }
                            }

                            MyCodeCard(code: myFriendCode, isLive: supabase.isSignedIn)

                            PhotoMemoryStrip(
                                memories: PhotoMemory.visible(memories, userId: supabase.session?.userId),
                                onAdd: { showCapture = true },
                                onSelect: { selectedMemory = $0 }
                            )

                            if let top = needsAttention.first {
                                CareCard(member: top)
                            }
                            if let buddy = soberBuddy {
                                SoberBuddyCard(member: buddy, canDrive: mayDrive(buddy))
                            }
                            activeSection
                            homeSection
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                        .padding(.bottom, 12)
                    }
                    .safeAreaInset(edge: .bottom) {
                        // SOS reaches all friends via the profile flag (server
                        // poll) and, if you are in a jam, its participants too.
                        SOSBar(isActive: sosActive) { toggleSOS() }
                    }
                }
            }
        }
        .task {
            myFriendCode = resolvedFriendCode()
        }
        .alert("SOS", isPresented: $showSOSInfo) {
            Button("Anmelden") { showAuth = true }
            Button("Jam öffnen") { showJam = true }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("SOS erreicht deine Freunde, sobald du angemeldet bist. Ohne Anmeldung funktioniert SOS nur in einem aktiven Jam.")
        }
        .alert("SOS", isPresented: $showSOSFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            // myFriendSOS is back to what the server still has.
            Text(myFriendSOS
                 ? "SOS konnte nicht beendet werden, deine Freunde sehen es noch. Prüfe deine Verbindung und versuch es nochmal."
                 : "SOS wurde nicht an deine Freunde gesendet. Prüfe deine Verbindung und versuch es nochmal. Bei Gefahr ruf direkt den Notruf 112.")
        }
        .confirmationDialog(
            "Freund entfernen?",
            isPresented: Binding(
                get: { memberToDelete != nil },
                set: { if !$0 { memberToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Entfernen", role: .destructive) {
                if let member = memberToDelete {
                    deleteMember(member)
                }
                memberToDelete = nil
            }
            Button("Abbrechen", role: .cancel) { memberToDelete = nil }
        } message: {
            Text(memberToDelete.map { "\($0.name) wird aus deiner Liste entfernt." } ?? "")
        }
        .onChange(of: supabase.myProfile?.friendCode) { _, newCode in
            if let newCode { myFriendCode = newCode }
        }
        // Re-keyed on both sign-in and scenePhase: when the app leaves the
        // foreground the id changes, SwiftUI cancels this task (the loop's
        // sleep throws and it returns), so no network polling runs in the
        // background. Returning to .active restarts it.
        .task(id: SyncTaskKey(signedIn: supabase.isSignedIn, active: scenePhase == .active)) {
            guard supabase.isSignedIn, scenePhase == .active else { return }
            try? await supabase.syncMyProfile()
            await syncFriendsLoop()
        }
        .sheet(isPresented: $showAddFriend) {
            AddFriendSheet()
        }
        .sheet(isPresented: $showJam) {
            JamTabView()
        }
        .sheet(isPresented: $showCapture) {
            PhotoCaptureView()
        }
        .sheet(isPresented: $showAuth) {
            AuthGate()
        }
        .sheet(item: $selectedMemory) { memory in
            PhotoDetailView(memory: memory) { selectedMemory = nil }
        }
        .sheet(item: $profileMember) { member in
            FriendProfileSheet(member: member) {
                profileMember = nil
                memberToDelete = member
            }
        }
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: 24) {
            Spacer()

            if let jam = jamService.currentJam {
                ActiveJamBanner(jam: jam) { showJam = true }
                    .padding(.horizontal, 20)
            }

            MyCodeCard(code: myFriendCode, isLive: supabase.isSignedIn)
                .padding(.horizontal, 20)

            VStack(spacing: 8) {
                Image(systemName: "person.badge.plus")
                    .font(.system(size: 44, weight: .ultraLight))
                    .foregroundStyle(Color.appTextMuted)

                Text("Noch keine Freunde")
                    .font(.appBodyBold)
                    .foregroundStyle(Color.appText)

                Text("Teile deinen Code und füge Freunde per Code hinzu.")
                    .font(.appCaption)
                    .foregroundStyle(Color.appTextDim)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }

            Button { showAddFriend = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Freund hinzufügen")
                        .font(.appBodyBold)
                }
                .foregroundStyle(Color.appAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.appAccent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(Color.appAccent.opacity(0.3), lineWidth: 0.5)
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)

            Spacer()
        }
    }

    // MARK: Sections

    @ViewBuilder
    private var activeSection: some View {
        if !active.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel(text: "AKTIV")
                memberCard(members: active)
            }
        }
    }

    @ViewBuilder
    private var homeSection: some View {
        if !atHome.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel(text: "SICHER ZUHAUSE")
                memberCard(members: atHome)
                    .opacity(0.58)
            }
        }
    }

    private func memberCard(members: [CrewMember]) -> some View {
        VStack(spacing: 0) {
            ForEach(members) { member in
                SwipeToDeleteRow(onDelete: { memberToDelete = member }) {
                    VStack(spacing: 0) {
                        CrewMemberRow(member: member, mayDrive: mayDrive(member)) {
                            member.isHome.toggle()
                            context.saveLogged()
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { profileMember = member }
                        .contextMenu {
                            Button {
                                profileMember = member
                            } label: {
                                Label("Profil anzeigen", systemImage: "person.crop.circle")
                            }
                            Button {
                                member.isSoberBuddy.toggle()
                                context.saveLogged()
                            } label: {
                                Label(
                                    member.isSoberBuddy ? "Nicht mehr Fahrer" : "Als Fahrer markieren",
                                    systemImage: member.isSoberBuddy ? "car.fill" : "car"
                                )
                            }
                            Button(role: .destructive) {
                                memberToDelete = member
                            } label: {
                                Label("Entfernen", systemImage: "trash")
                            }
                        }
                        if member.id != members.last?.id {
                            Divider()
                                .background(Color.appBorder)
                                .padding(.leading, 68)
                        }
                    }
                }
            }
        }
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.appBorder, lineWidth: 0.5)
        )
    }

    // MARK: Actions

    private func deleteMember(_ member: CrewMember) {
        // Remove the server-side follow edge too; the id is resolved via the
        // stored code because CrewMember does not persist the user id.
        if supabase.isSignedIn, let code = member.friendCode, !code.isEmpty {
            Task {
                if let profile = try? await supabase.lookupFriend(code: code) {
                    try? await supabase.removeFriendship(friendID: profile.id)
                }
            }
        }
        context.delete(member)
        context.saveLogged()
    }

    // MARK: Friend code

    private func resolvedFriendCode() -> String {
        if let code = supabase.myProfile?.friendCode { return code }
        if let saved = UserDefaults.standard.string(forKey: "myFriendCode") { return saved }
        let code = JamCodeGenerator.generate()
        UserDefaults.standard.set(code, forKey: "myFriendCode")
        return code
    }

    // MARK: Live sync

    private func syncFriendsLoop() async {
        while !Task.isCancelled {
            await syncFriendsBAC()
            // Refresh joinable friend jams for the banner while not in a jam.
            await jamService.refreshFriendJamsForLobby(
                friendCodes: allMembers.compactMap(\.friendCode)
            )
            do {
                try await Task.sleep(for: .seconds(60))
            } catch {
                return
            }
        }
    }

    private func syncFriendsBAC() async {
        let codes = allMembers.compactMap { $0.friendCode }.filter { !$0.isEmpty }
        guard !codes.isEmpty else { return }
        guard let fresh = try? await supabase.fetchFriendsBAC(codes: codes) else { return }

        // Keep my own mirrored SOS state in step with the server in case it was
        // set from another device.
        myFriendSOS = supabase.myProfile?.sosActive ?? myFriendSOS

        let dangerLimit = profile?.dangerThreshold ?? 1.5

        for p in fresh {
            guard let member = allMembers.first(where: {
                $0.friendCode?.uppercased() == p.friendCode.uppercased()
            }) else { continue }

            member.isSharing = p.isSharing
            member.currentBAC = p.isSharing ? (p.currentBac ?? 0) : 0
            member.lastDrinkTimestamp = p.isSharing ? p.bacUpdatedAt : nil
            member.isProbationaryDriver = p.isProbationary
            member.isMutual = p.isMutual ?? true

            // Friend SOS: notify on the rising edge (was off, now on), only if mutual.
            if p.sosActive, member.isMutual, !member.sosActive {
                await NotificationService.notifyNow(
                    id: "promille.friend.sos.\(member.id.uuidString)",
                    title: "SOS von \(member.name)",
                    body: "\(member.name) braucht Hilfe. Tippe, um das Profil zu öffnen."
                )
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            }
            member.sosActive = p.sosActive

            // High-BAC warning, once per episode, only if enabled for this friend.
            if member.alertWhenHigh {
                if member.estimatedBAC >= dangerLimit, !member.highAlertFired {
                    member.highAlertFired = true
                    await NotificationService.notifyNow(
                        id: "promille.friend.high.\(member.id.uuidString)",
                        title: "\(member.name) trinkt viel",
                        body: "\(member.name) liegt rechnerisch bei \(member.estimatedBAC.permilleString). Vielleicht mal nachfragen."
                    )
                } else if member.estimatedBAC < dangerLimit, member.highAlertFired {
                    member.highAlertFired = false   // reset so the next episode can alert again
                }
            }
        }
        context.saveLogged()
    }

    // MARK: SOS

    private var sosActive: Bool { myFriendSOS || jamService.mySOSActive }

    private func toggleSOS() {
        let willActivate = !sosActive
        // No channel available without sign-in and without a jam.
        if !supabase.isSignedIn && jamService.currentJam == nil {
            showSOSInfo = true
            return
        }
        if willActivate {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
        if supabase.isSignedIn {
            myFriendSOS = willActivate
            Task {
                do {
                    try await supabase.setSOS(willActivate)
                } catch {
                    myFriendSOS = !willActivate
                    showSOSFailed = true
                }
            }
        }
        if jamService.currentJam != nil {
            jamService.mySOSActive = willActivate
        }
    }

    // MARK: Friend jams

    private func joinFriendJam(_ jam: Jam) {
        guard joiningJamID == nil else { return }
        joiningJamID = jam.id
        Task {
            try? await jamService.joinJamFromFriend(jam)
            joiningJamID = nil   // success swaps the banner for ActiveJamBanner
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
