import Foundation
import UIKit

// MARK: - Supabase trigger for empty-jam cleanup
//
// Run once in Supabase SQL Editor to auto-delete jams with 0 participants
// or when the host leaves:
//
// CREATE OR REPLACE FUNCTION check_jam_cleanup()
// RETURNS TRIGGER LANGUAGE plpgsql AS $$
// BEGIN
//   -- If the departing participant was the host, delete the entire jam
//   IF (SELECT host_user_id FROM jams WHERE id = OLD.jam_id) = OLD.user_id THEN
//     DELETE FROM jams WHERE id = OLD.jam_id;
//   -- Otherwise, if no participants are left, delete the jam
//   ELSIF (SELECT COUNT(*) FROM jam_participants WHERE jam_id = OLD.jam_id) = 0 THEN
//     DELETE FROM jams WHERE id = OLD.jam_id;
//   END IF;
//   RETURN OLD;
// END;
// $$;
//
// DROP TRIGGER IF EXISTS trg_check_jam_cleanup ON jam_participants;
// CREATE TRIGGER trg_check_jam_cleanup
// AFTER DELETE ON jam_participants
// FOR EACH ROW EXECUTE FUNCTION check_jam_cleanup();

// MARK: - JamError

enum JamError: LocalizedError {
    case notFound
    case notSignedIn
    case friendsOnly
    case alreadyInJam

    var errorDescription: String? {
        switch self {
        case .notFound:    return "Kein Jam mit diesem Code gefunden."
        case .notSignedIn: return "Du musst angemeldet sein, um einem Jam beizutreten."
        case .friendsOnly: return "Dieser Jam ist nur für Freunde des Hosts. Füge zuerst den Freundes-Code des Hosts hinzu."
        case .alreadyInJam: return "Du bist schon in einem Jam oder trittst gerade einem bei."
        }
    }
}

// MARK: - PhotoShareError

enum PhotoShareError: LocalizedError {
    case sharingDisabled
    case noPeers

    var errorDescription: String? {
        switch self {
        case .sharingDisabled: return "Foto-Teilen ist in deinen Privatsphäre-Einstellungen deaktiviert."
        case .noPeers:         return "Kein Teilnehmer in Bluetooth-Reichweite. Fotos werden direkt zwischen Geräten übertragen."
        }
    }
}

// MARK: - JamService

@MainActor
@Observable
final class JamService {

    var currentJam: Jam?
    var availableJamsNearby: [Jam]       = []
    var availableJamsFromFriends: [Jam]  = []
    var mySettings: JamSettings          = JamSettings()
    var receivedPhotos: [JamPhotoPayload] = []  // photos received from peers in current jam
    // Latest round-roulette draw (locally started or received); the active jam
    // view presents the spin sheet for it and clears it on dismiss.
    var incomingRoulette: JamRoulettePayload?
    var incomingArcadeRound: JamArcadeRoundPayload?
    var arcadeResults: [JamArcadeResultPayload] = []

    // Jam invites addressed to the current user, polled app-wide (not just
    // while the lobby is on screen) so an invite arrives even if the invitee
    // is elsewhere in the app. Mirrors Android's JamService invitation poll.
    // Only the account they were fetched for sees them: after a sign-out or an
    // account switch the list is empty at once.
    var invitations: [PendingJamInvite] {
        get {
            guard let fetched = fetchedInvitations, fetched.userID == supabase.session?.userId else { return [] }
            return fetched.list
        }
        set { fetchedInvitations = supabase.session.map { (userID: $0.userId, list: newValue) } }
    }
    private var fetchedInvitations: (userID: String, list: [PendingJamInvite])?

    // Water-chug leaderboard for the current jam (best time per participant).
    var waterScores: [WaterScore] = []

    // Locally stored friend codes (from CrewMember), set by the lobby before
    // browsing. Used to filter "Von Freunden" jams and to verify access to
    // friends-only jams when joining per code.
    var friendCodes: [String] = []

    // Cap on kept jam photos; ~200 KB each, so this bounds memory to ~6 MB.
    private let maxReceivedPhotos = 30

    // Set by HomeView whenever the user's BAC changes.
    var myCurrentBAC: Double = UserDefaults.widgetShared.double(forKey: UserDefaults.keyCurrentBAC) {
        didSet {
            if myCurrentBAC != oldValue {
                updateLocalParticipant()
                broadcastNow()
            }
        }
    }
    var myCurrentStatus: String? = nil {
        didSet {
            if myCurrentStatus != oldValue {
                updateLocalParticipant()
                broadcastNow()
            }
        }
    }
    var mySOSActive: Bool = false {
        didSet {
            if mySOSActive != oldValue {
                updateLocalParticipant()
                // Both directions bypass the server throttle: the SOS itself is
                // urgent, and the all-clear must not linger for 30 s either.
                broadcastNow(force: true)
            }
        }
    }

    private let multipeer = MultipeerService()
    private let supabase: SupabaseService

    // Stable ID for the local user's participant row within the current jam session.
    // Regenerated per jam join/create to avoid stale IDs across sessions.
    private var myParticipantID = UUID()
    // Track how we joined so broadcastNow sends the correct connection type.
    private var myConnectionType: JamParticipant.ConnectionType = .code

    // True only while hosting the current jam. A plain hostUserID comparison is
    // unreliable for anonymous proximity hosts (empty id == nil session), so the
    // host role is tracked explicitly. Drives the kick permission.
    private(set) var amHost = false

    // Set once our own participant row has been seen on the server. Used to
    // detect a host-initiated kick: if we were present and then vanish from the
    // server list, the host removed us and we leave the jam locally.
    private var confirmedOnServer = false

    private var statusTimer: Timer?
    private var pollTimer: Timer?
    private var arcadePollTimer: Timer?
    private var invitationPollTimer: Timer?
    private var notifiedInvitationIDs: Set<UUID> = []
    private var lastBroadcastTime: Date = .distantPast
    private var myJoinedAt: Date?
    // Draw id of the roulette already presented, so the same draw arriving over
    // both transports (Bluetooth + server poll) is shown at most once.
    private var lastRouletteID: UUID?
    private var lastRouletteStarterID: UUID?
    private var lastRouletteReceivedAt: Date?
    private var lastArcadeRoundID: UUID?
    private var lastArcadeReceivedAt: Date?
    private var lastArcadeStarterID: UUID?

    // CRDT tombstones: participants who left/were kicked recently, so a stale
    // broadcast arriving late (e.g. after an offline peer reconnects) cannot
    // resurrect them. Bounded by a TTL; after that a genuine rejoin is allowed.
    private var tombstones: [UUID: Date] = [:]
    private let tombstoneTTL: TimeInterval = 180

    private func tombstone(_ id: UUID) { tombstones[id] = Date() }

    private func isTombstoned(_ id: UUID) -> Bool {
        guard let t = tombstones[id] else { return false }
        if Date().timeIntervalSince(t) > tombstoneTTL { tombstones[id] = nil; return false }
        return true
    }

    init(supabase: SupabaseService) {
        self.supabase = supabase
        setupMultipeerCallbacks()
        startInvitationPolling()
    }

    // MARK: Setup

    private func setupMultipeerCallbacks() {
        multipeer.onStatusReceived = { [weak self] broadcast in
            self?.handleProximityBroadcast(broadcast)
        }
        multipeer.onJamFound = { [weak self] jam in
            guard let self else { return }
            if !self.availableJamsNearby.contains(where: { $0.id == jam.id }) {
                self.availableJamsNearby.append(jam)
            }
        }
        multipeer.onPhotoReceived = { [weak self] photo in
            self?.appendPhoto(photo)
        }
        multipeer.onControlReceived = { [weak self] control in
            self?.handleControl(control)
        }
        multipeer.onRouletteReceived = { [weak self] payload in
            self?.presentRoulette(payload)
        }
        multipeer.onWaterReceived = { [weak self] payload in
            guard let self, payload.jamID == self.currentJam?.id else { return }
            switch payload.kind {
            case .reset:  self.waterScores.removeAll()
            case .result: self.applyWaterScore(WaterScore(id: payload.participantID, name: payload.name, ms: payload.milliseconds))
            }
        }
        multipeer.onArcadeRoundReceived = { [weak self] payload in
            self?.presentArcadeRound(payload)
        }
        multipeer.onArcadeResultReceived = { [weak self] payload in
            self?.applyArcadeResult(payload)
        }
    }

    // MARK: Water leaderboard

    // Keeps the best (lowest) time per participant.
    private func applyWaterScore(_ score: WaterScore) {
        if let i = waterScores.firstIndex(where: { $0.id == score.id }) {
            if score.ms < waterScores[i].ms { waterScores[i] = score }
        } else {
            waterScores.append(score)
        }
        waterScores.sort { $0.ms < $1.ms }
    }

    // Submits the local user's finished water-chug time and broadcasts it.
    func submitWaterTime(_ milliseconds: Int) {
        guard let jam = currentJam else { return }
        let name = supabase.myProfile?.displayName ?? UIDevice.current.name
        applyWaterScore(WaterScore(id: myParticipantID, name: name, ms: milliseconds))
        multipeer.broadcastWater(WaterPayload(
            jamID: jam.id, kind: .result, participantID: myParticipantID,
            name: name, milliseconds: milliseconds
        ))
        // Online members (no Bluetooth link) get it via the server poll. The
        // participant id is derived server-side from membership, not sent.
        if jam.visibility.usesServer {
            Task { try? await supabase.submitJamWaterTime(
                jamID: jam.id, name: name, ms: milliseconds
            ) }
        }
    }

    // Clears the leaderboard for everyone in the jam.
    func resetWaterLeaderboard() {
        guard let jam = currentJam else { return }
        waterScores.removeAll()
        multipeer.broadcastWater(WaterPayload(
            jamID: jam.id, kind: .reset, participantID: myParticipantID, name: "", milliseconds: 0
        ))
        if jam.visibility.usesServer {
            Task { try? await supabase.resetJamWater(jam.id) }
        }
    }

    func canRestartArcade(_ round: JamArcadeRoundPayload) -> Bool {
        round.jamID == currentJam?.id && round.starterID == myParticipantID
    }

    func startArcade(_ game: JamArcadeGame, replacing previous: JamArcadeRoundPayload? = nil) {
        guard let jam = currentJam else { return }
        if let previous {
            guard canRestartArcade(previous) else { return }
        } else if let receivedAt = lastArcadeReceivedAt,
                  Date().timeIntervalSince(receivedAt) <= 180 {
            guard lastArcadeStarterID == myParticipantID else { return }
        }

        let now = Date()
        let startAt = now.addingTimeInterval(5)
        let signalAt = game == .reactionRoyale
            ? startAt.addingTimeInterval(Double.random(in: 2.5...5.5))
            : nil
        let round = JamArcadeRoundPayload(
            id: UUID(),
            jamID: jam.id,
            game: game,
            starterID: myParticipantID,
            starterName: supabase.myProfile?.displayName ?? UIDevice.current.name,
            startAt: startAt,
            signalAt: signalAt,
            durationSeconds: game == .balanceBattle ? 10 : 5
        )
        multipeer.broadcastArcadeRound(round)
        presentArcadeRound(round)
        if jam.visibility.usesServer {
            Task { try? await supabase.setJamArcadeRound(round) }
        }
    }

    func submitArcadeResult(value: Double, disqualified: Bool = false) {
        guard let jam = currentJam, let round = incomingArcadeRound else { return }
        guard !arcadeResults.contains(where: { $0.participantID == myParticipantID && $0.roundID == round.id }) else { return }
        let result = JamArcadeResultPayload(
            jamID: jam.id,
            roundID: round.id,
            participantID: myParticipantID,
            participantName: supabase.myProfile?.displayName ?? UIDevice.current.name,
            value: min(600_000, max(0, value)),
            disqualified: disqualified,
            submittedAt: Date()
        )
        applyArcadeResult(result)
        multipeer.broadcastArcadeResult(result)
        if jam.visibility.usesServer {
            Task { try? await supabase.submitJamArcadeResult(result) }
        }
    }

    func closeArcade() {
        incomingArcadeRound = nil
        arcadeResults.removeAll()
        stopArcadePolling()
    }

    private func presentArcadeRound(_ round: JamArcadeRoundPayload) {
        guard round.jamID == currentJam?.id else { return }
        guard round.id != lastArcadeRoundID else { return }
        lastArcadeRoundID = round.id
        lastArcadeStarterID = round.starterID
        lastArcadeReceivedAt = Date()
        arcadeResults.removeAll()
        incomingArcadeRound = round
        if currentJam?.visibility.usesServer == true { startArcadePolling() }
    }

    private func applyArcadeResult(_ result: JamArcadeResultPayload) {
        guard result.jamID == currentJam?.id,
              result.roundID == incomingArcadeRound?.id else { return }
        if let index = arcadeResults.firstIndex(where: { $0.participantID == result.participantID }) {
            if result.submittedAt >= arcadeResults[index].submittedAt { arcadeResults[index] = result }
        } else {
            arcadeResults.append(result)
        }
    }

    private func startArcadePolling() {
        arcadePollTimer?.invalidate()
        arcadePollTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.syncArcadeGame() }
        }
        Task { await syncArcadeGame() }
    }

    private func stopArcadePolling() {
        arcadePollTimer?.invalidate()
        arcadePollTimer = nil
    }

    private func syncArcadeGame() async {
        guard let jam = currentJam, jam.visibility.usesServer else {
            stopArcadePolling()
            return
        }
        guard let round = incomingArcadeRound else {
            stopArcadePolling()
            return
        }
        if Date().timeIntervalSince(round.startAt) > round.durationSeconds + 15 {
            stopArcadePolling()
        }
        if let results = try? await supabase.fetchJamArcadeResults(jamID: jam.id, roundID: round.id) {
            for result in results { applyArcadeResult(result) }
        }
    }

    // MARK: Round roulette

    // Picks a random participant to buy the next round and broadcasts the draw so
    // every peer shows the same spin and loser. Anyone can start a fresh game;
    // only its starter can replace it during the active 120-second window.
    func startRoulette() {
        startRoulette(replacing: nil)
    }

    func canRerollRoulette(_ payload: JamRoulettePayload) -> Bool {
        payload.jamID == currentJam?.id && payload.starterID == myParticipantID
    }

    func rerollRoulette(_ payload: JamRoulettePayload) {
        guard canRerollRoulette(payload) else { return }
        startRoulette(replacing: payload)
    }

    private func startRoulette(replacing previous: JamRoulettePayload?) {
        guard let jam = currentJam else { return }
        if let previous {
            guard previous.jamID == jam.id, previous.starterID == myParticipantID else { return }
        } else if let receivedAt = lastRouletteReceivedAt,
                  Date().timeIntervalSince(receivedAt) <= 120 {
            guard lastRouletteStarterID == myParticipantID else { return }
        }
        let names = jam.participants.map(\.displayName)
        guard names.count >= 2 else { return }
        let winner = Int.random(in: 0..<names.count)
        let starter = supabase.myProfile?.displayName ?? "Jemand"
        let payload = JamRoulettePayload(
            jamID: jam.id, participants: names, winnerIndex: winner,
            starterName: starter, starterID: myParticipantID
        )
        multipeer.broadcastRoulette(payload)
        presentRoulette(payload)     // show it locally too (and record the draw id)
        // Online members (no Bluetooth link) get the same draw via the server poll.
        if jam.visibility.usesServer {
            Task { try? await supabase.setJamRoulette(payload) }
        }
    }

    // Presents a roulette draw exactly once, regardless of which transport (or
    // both) delivered it. De-duplicates on the shared draw id.
    private func presentRoulette(_ payload: JamRoulettePayload) {
        guard payload.jamID == currentJam?.id else { return }
        guard payload.id != lastRouletteID else { return }
        lastRouletteID = payload.id
        lastRouletteStarterID = payload.starterID
        lastRouletteReceivedAt = Date()
        incomingRoulette = payload
    }

    // MARK: Debug tooling (admin-only)
    //
    // Injects synthetic participants into the local roster so social features
    // (roulette, water contest, roster, kick) can be tested solo without a
    // second device. Fakes use connectionType .proximity, which syncParticipants
    // keeps across server polls, so they persist like anonymous Bluetooth peers.
    // Their ids are tracked so removal never touches real proximity peers.
    private static let debugFakeNames = ["Mia", "Ben", "Lena", "Tom", "Sara",
                                         "Jonas", "Emma", "Paul", "Lisa", "Max"]
    private var debugFakeIDs: Set<UUID> = []

    var debugFakeParticipantCount: Int {
        guard let jam = currentJam else { return 0 }
        return jam.participants.filter { debugFakeIDs.contains($0.id) }.count
    }

    func addFakeParticipant() {
        guard var jam = currentJam else { return }
        let name = Self.debugFakeNames.randomElement() ?? "Testperson"
        let id = UUID()
        let fake = JamParticipant(
            id: id,
            userID: nil,
            displayName: name,
            avatar: String(name.prefix(1)).uppercased(),
            joinedAt: Date(),
            connectionType: .proximity,
            currentBAC: Double.random(in: 0.0...1.6),
            currentStatus: nil,
            hasSOSActive: false,
            lastUpdated: Date(),
            sharedSettings: nil
        )
        debugFakeIDs.insert(id)
        jam.participants.upsert(fake)
        currentJam = jam
    }

    func removeFakeParticipants() {
        guard var jam = currentJam else { return }
        jam.participants.removeAll { debugFakeIDs.contains($0.id) }
        debugFakeIDs.removeAll()
        currentJam = jam
    }

    private func appendPhoto(_ photo: JamPhotoPayload) {
        receivedPhotos.append(photo)
        if receivedPhotos.count > maxReceivedPhotos {
            receivedPhotos.removeFirst(receivedPhotos.count - maxReceivedPhotos)
        }
    }

    // MARK: Photo sharing

    func sendPhoto(_ image: UIImage) throws {
        guard currentJam != nil else { return }
        guard mySettings.sharePhotos else { throw PhotoShareError.sharingDisabled }
        guard multipeer.hasConnectedPeers else { throw PhotoShareError.noPeers }
        let name = supabase.myProfile?.displayName ?? UIDevice.current.name
        // Pin the photo to the current Promille, honoring the share-BAC setting.
        let bac = mySettings.shareBAC ? myCurrentBAC : nil
        multipeer.broadcastPhoto(image, senderName: name, senderBAC: bac)
        // Add to own strip immediately so the sender sees the photo without waiting
        let jpeg = image.jpegData(compressionQuality: 0.7) ?? Data()
        appendPhoto(JamPhotoPayload(senderName: "Du", jpegData: jpeg, senderBAC: bac))
    }

    // MARK: Browsing (for lobby)

    func startBrowsing() {
        availableJamsNearby.removeAll()
        availableJamsFromFriends.removeAll()
        multipeer.startBrowsing()
        Task { await fetchFriendJams() }
    }

    func stopBrowsing() {
        multipeer.stopBrowsing()
    }

    // MARK: One jam at a time

    // True while a create or join waits for the server. The lobby and the
    // friends tab can both start one; the second used to replace the first and
    // leave our participant row behind in that jam.
    private var isEntering = false

    private func beginEntering() throws {
        guard !isEntering, currentJam == nil else { throw JamError.alreadyInJam }
        isEntering = true
    }

    // MARK: Create

    @discardableResult
    func createJam(visibility: Jam.JamVisibility, settings: JamSettings) async throws -> Jam {
        try beginEntering()
        defer { isEntering = false }
        // Server registration happens BEFORE any local state changes: if it
        // throws, no half-created jam (active UI + advertising, but no server
        // row and no timers) is left behind.
        if visibility.usesServer, !supabase.isSignedIn {
            throw JamError.notSignedIn
        }

        mySettings = settings
        myParticipantID = UUID()
        myJoinedAt = Date()
        myConnectionType = .code
        amHost = true
        confirmedOnServer = false
        let jam = Jam(
            id: UUID(),
            code: JamCodeGenerator.generate(),
            hostUserID: supabase.session?.userId ?? "",
            hostName: supabase.myProfile?.displayName ?? UIDevice.current.name,
            createdAt: Date(),
            visibility: visibility,
            settings: settings,
            participants: [makeMyParticipant(type: .code)]
        )

        if visibility.usesServer {
            try await supabase.publishJam(jam)
        }

        currentJam = jam
        multipeer.resetAndStartAdvertising(jam)  // clean slate for new host session

        AchievementCatalog.totalJamsCreated += 1
        startTimers(useServer: visibility.usesServer)
        return jam
    }

    // MARK: Join per Code

    func joinJamByCode(_ code: String) async throws {
        try beginEntering()
        defer { isEntering = false }
        myParticipantID = UUID()
        guard let jam = try await supabase.findJamByCode(code) else {
            throw JamError.notFound
        }
        // Friends-only jams stay friends-only even with a leaked code: the
        // host must be in the local friend list.
        if jam.visibility == .friendsOnly {
            let hostCode = try await supabase.friendCode(ofUser: jam.hostUserID)
            let mine = Set(friendCodes.map { SupabaseService.sanitizeCode($0) })
            guard let hc = hostCode, mine.contains(SupabaseService.sanitizeCode(hc)) else {
                throw JamError.friendsOnly
            }
        }
        // Register in Supabase so the host and other participants see us in syncParticipants().
        // Ignore 409 Conflict (already in the table from a previous session).
        if jam.visibility.usesServer {
            try await supabase.joinJam(jam.id, participantID: myParticipantID, initialBAC: mySettings.shareBAC ? myCurrentBAC : nil)
        }
        joinJam(jam, via: .code)
    }

    // MARK: Join per Proximity

    func joinJamNearby(_ jam: Jam) async throws {
        try beginEntering()
        defer { isEntering = false }
        myParticipantID = UUID()
        // If the jam also uses a Supabase server, register there too so non-proximity
        // peers can see us when they poll.
        if jam.visibility.usesServer {
            try? await supabase.joinJam(
                jam.id, participantID: myParticipantID,
                initialBAC: mySettings.shareBAC ? myCurrentBAC : nil,
                connectionType: JamParticipant.ConnectionType.proximity.rawValue
            )
        }
        joinJam(jam, via: .proximity)
    }

    // MARK: Join from Friend

    func joinJamFromFriend(_ jam: Jam) async throws {
        try beginEntering()
        defer { isEntering = false }
        myParticipantID = UUID()
        try await supabase.joinJam(
            jam.id, participantID: myParticipantID,
            initialBAC: mySettings.shareBAC ? myCurrentBAC : nil,
            connectionType: JamParticipant.ConnectionType.friend.rawValue
        )
        joinJam(jam, via: .friend)
    }

    // MARK: Leave
    //
    // Host leaving: delete the entire Jam (no orphaned rows).
    // Guest leaving: remove only this participant row; a Supabase trigger
    // cleans up the jam if no participants remain.

    func leaveJam() {
        guard let jam = currentJam else { return }

        // Ghost jam: a leaving host hands the role to an elected member instead of
        // ending the jam, as long as someone else is still in it. handoffHost flips
        // amHost to false, so the teardown below proceeds as a normal guest leave
        // and the jam lives on.
        var electedHostUserID: String? = nil
        var electedHostName: String? = nil
        if amHost {
            let others = jam.participants.filter { $0.id != myParticipantID }
            if let elected = electHost(excluding: supabase.session?.userId, from: others) {
                handoffHost(to: elected)
                electedHostUserID = elected.userID
                electedHostName   = elected.displayName
            }
        }
        let isHost = amHost   // false now if we just handed the role off

        // Tell connected peers we are leaving so they drop us right away, while
        // the session is still up. Done before stopAll() tears it down.
        multipeer.broadcastControl(
            JamControl(action: .leave, jamID: jam.id,
                       participantID: myParticipantID, userID: supabase.session?.userId,
                       senderParticipantID: myParticipantID, senderUserID: supabase.session?.userId)
        )
        stopTimers()
        multipeer.stopAll()
        availableJamsNearby.removeAll()
        availableJamsFromFriends.removeAll()
        receivedPhotos.removeAll()     // clear photos so next jam starts fresh
        waterScores.removeAll()        // games are per-jam; do not leak into the next
        incomingRoulette = nil
        lastRouletteID = nil
        lastRouletteStarterID = nil
        lastRouletteReceivedAt = nil
        incomingArcadeRound = nil
        arcadeResults.removeAll()
        lastArcadeRoundID = nil
        lastArcadeStarterID = nil
        lastArcadeReceivedAt = nil
        amHost = false
        confirmedOnServer = false
        currentJam = nil               // immediate: UI transitions to lobby right away
        Task {
            guard jam.visibility.usesServer else { return }
            if isHost {
                try? await supabase.deleteJam(jam.id)
            } else {
                // Ghost handoff: repoint the server host to the elected member
                // BEFORE deleting our own row, so the empty-jam/host cleanup trigger
                // sees a different host and keeps the jam alive.
                if let newUID = electedHostUserID {
                    try? await supabase.updateJamHost(
                        jamID: jam.id, hostUserID: newUID, hostName: electedHostName ?? "")
                }
                try? await supabase.leaveJam(jam.id)
            }
        }
    }

    // MARK: Kick (host only)
    //
    // Removes a participant from the jam. The local list updates immediately, a
    // control message tells the kicked client and the other peers to drop them,
    // and on server jams the participant row is deleted so polling does not
    // re-add them. The kicked client also detects its own removal in
    // syncParticipants when out of Bluetooth range.

    func canKick(_ participant: JamParticipant) -> Bool {
        guard amHost else { return false }
        if participant.id == myParticipantID { return false }
        if let uid = participant.userID, uid == supabase.session?.userId { return false }
        return true
    }

    func kickParticipant(_ participant: JamParticipant) {
        guard let jam = currentJam, canKick(participant) else { return }
        tombstone(participant.id)   // keep a stale broadcast from re-adding them
        var mutableJam = jam
        mutableJam.participants.removeAll { $0.id == participant.id }
        currentJam = mutableJam

        multipeer.broadcastControl(
            JamControl(action: .kick, jamID: jam.id,
                       participantID: participant.id, userID: participant.userID,
                       senderParticipantID: myParticipantID, senderUserID: supabase.session?.userId)
        )

        if jam.visibility.usesServer {
            Task { try? await supabase.removeParticipant(jamID: jam.id, participant: participant) }
        }
    }

    // MARK: Host transfer & ghost-jam election

    // Deterministic host election: every remaining client runs this and agrees on
    // the same new host without a server round-trip. Rule (per the ghost-jam spec):
    // the member with the LOWEST shared BAC, tie-broken by the LONGEST jam history
    // (earliest joinedAt), then a stable id order. A member who hides their BAC
    // (nil) is treated as the least suitable so a known-sober member wins.
    private func electHost(excluding excludedUserID: String?, from participants: [JamParticipant]) -> JamParticipant? {
        let candidates = participants.filter { p in
            if let ex = excludedUserID, let uid = p.userID, uid == ex { return false }
            return true
        }
        return candidates.min { a, b in
            let abac = a.currentBAC ?? .greatestFiniteMagnitude
            let bbac = b.currentBAC ?? .greatestFiniteMagnitude
            if abac != bbac { return abac < bbac }
            if a.joinedAt != b.joinedAt { return a.joinedAt < b.joinedAt }
            return a.id.uuidString < b.id.uuidString
        }
    }

    func canTransferHost(_ participant: JamParticipant) -> Bool {
        guard amHost, let jam = currentJam, participant.id != myParticipantID else { return false }
        // A server-backed jam's host must own an account row to hold the host slot.
        if jam.visibility.usesServer && participant.userID == nil { return false }
        return true
    }

    // Explicit, host-initiated handover (the host stays in the jam as a guest).
    func transferHost(to participant: JamParticipant) {
        guard let jam = currentJam, canTransferHost(participant) else { return }
        handoffHost(to: participant)
        if jam.visibility.usesServer, let uid = participant.userID {
            Task { try? await supabase.updateJamHost(
                jamID: jam.id, hostUserID: uid, hostName: participant.displayName) }
        }
    }

    // Local + proximity handoff with no server write: updates who we show as host,
    // drops our own host role, stops advertising, and tells peers over Bluetooth.
    // The server write is sequenced by the caller so it cannot race a host delete.
    private func handoffHost(to participant: JamParticipant) {
        guard var jam = currentJam else { return }
        jam.hostUserID = participant.userID ?? ""
        jam.hostName   = participant.displayName
        currentJam = jam
        amHost = false
        multipeer.stopAdvertising()
        multipeer.broadcastControl(JamControl(
            action: .transferHost, jamID: jam.id,
            participantID: participant.id, userID: participant.userID,
            newHostName: participant.displayName,
            senderParticipantID: myParticipantID, senderUserID: supabase.session?.userId))
    }

    // Applies a host change announced by someone else (a transferHost control or a
    // deterministic re-election). Updates the shown host everywhere; if WE are the
    // new host, we promote ourselves: start advertising and claim the server slot.
    private func adoptHostChange(participantID: UUID, userID: String?, name: String) {
        guard var jam = currentJam else { return }
        jam.hostUserID = userID ?? ""
        jam.hostName   = name
        currentJam = jam
        let iAmNewHost = participantID == myParticipantID
            || (userID != nil && userID == supabase.session?.userId)
        guard iAmNewHost, !amHost else { return }
        amHost = true
        multipeer.startAdvertisingJam(jam)   // begin hosting (reuses the live session)
        if jam.visibility.usesServer, let uid = supabase.session?.userId {
            Task { try? await supabase.updateJamHost(jamID: jam.id, hostUserID: uid, hostName: name) }
        }
    }

    // Ghost jam: if the current host is no longer represented in the roster (left
    // silently, crashed, or went out of range past the staleness window), elect a
    // replacement deterministically so the jam keeps running. Server jams only:
    // proximity-only peers are never pruned, so "host absent" cannot be detected
    // there without a live-connection signal. Called from syncParticipants.
    private func reconcileHostPresence() {
        guard let jam = currentJam, jam.visibility.usesServer else { return }
        guard !jam.hostUserID.isEmpty else { return }

        // If we believe we are host, but the server jam's hostUserID is someone else
        // (e.g. an election took place while we were disconnected), step down immediately.
        if amHost {
            if let myUID = supabase.session?.userId, jam.hostUserID != myUID {
                amHost = false
                multipeer.stopAdvertising()
            }
            return
        }

        let hostPresent = jam.participants.contains { $0.userID == jam.hostUserID }
        if hostPresent { return }
        guard let elected = electHost(excluding: jam.hostUserID, from: jam.participants) else { return }
        adoptHostChange(participantID: elected.id, userID: elected.userID, name: elected.displayName)
    }

    // MARK: Control messages received (proximity)

    private func handleControl(_ control: JamControl) {
        guard var jam = currentJam, jam.id == control.jamID else { return }
        switch control.action {
        case .leave:
            // Sender validation: peers can only announce their own departure.
            // A forged leave for another participant is ignored.
            if let senderPID = control.senderParticipantID, senderPID != control.participantID {
                return
            }
            tombstone(control.participantID)
            jam.participants.removeAll {
                $0.id == control.participantID
                    || (control.userID != nil && $0.userID == control.userID)
            }
            currentJam = jam
        case .kick:
            // Sender validation: only the host can kick participants.
            let senderIsHost: Bool
            if !jam.hostUserID.isEmpty {
                senderIsHost = (control.senderUserID == jam.hostUserID)
            } else if let hostP = jam.participants.first(where: { $0.displayName == jam.hostName }) {
                senderIsHost = (control.senderParticipantID == hostP.id)
            } else {
                senderIsHost = false
            }
            guard senderIsHost else { return }

            let meTargeted = control.participantID == myParticipantID
                || (control.userID != nil && control.userID == supabase.session?.userId)
            if meTargeted {
                leaveJam()
            } else {
                tombstone(control.participantID)
                jam.participants.removeAll {
                    $0.id == control.participantID
                        || (control.userID != nil && $0.userID == control.userID)
                }
                currentJam = jam
            }
        case .transferHost:
            // Sender validation: only the current host can transfer host ownership.
            let senderIsHost: Bool
            if !jam.hostUserID.isEmpty {
                senderIsHost = (control.senderUserID == jam.hostUserID)
            } else if let hostP = jam.participants.first(where: { $0.displayName == jam.hostName }) {
                senderIsHost = (control.senderParticipantID == hostP.id)
            } else {
                senderIsHost = false
            }
            guard senderIsHost else { return }

            let name = control.newHostName
                ?? jam.participants.first(where: { $0.id == control.participantID })?.displayName
                ?? jam.hostName
            adoptHostChange(participantID: control.participantID, userID: control.userID, name: name)
        }
    }

    // MARK: Live privacy update

    func updateMySettings(_ settings: JamSettings) {
        mySettings = settings
        guard var jam = currentJam else { return }
        // Lookup by stable participant id: matching on userID would hit the
        // first nil-userID row for anonymous users, i.e. possibly a stranger.
        if let idx = jam.participants.firstIndex(where: { $0.id == myParticipantID }) {
            jam.participants[idx].sharedSettings = settings
            currentJam = jam
        }
        broadcastNow()
    }

    // MARK: Private join

    private func joinJam(_ jam: Jam, via type: JamParticipant.ConnectionType) {
        // Keep the user's own sharing preferences — do not overwrite with the host's settings.
        myConnectionType = type
        myJoinedAt = Date()
        let isReturningHost = !jam.hostUserID.isEmpty && (jam.hostUserID == supabase.session?.userId)
        amHost = isReturningHost
        confirmedOnServer = false
        var mutableJam = jam
        mutableJam.participants.upsert(makeMyParticipant(type: type))
        currentJam = mutableJam

        // If returning as the host, advertise; otherwise browse for proximity peers.
        // activeJamID gates multipeer connections to this jam's peers only.
        multipeer.activeJamID = jam.id
        if isReturningHost {
            multipeer.startAdvertisingJam(jam)
        } else {
            multipeer.startBrowsing()
        }
        startTimers(useServer: jam.visibility.usesServer)

        // Pull the existing roster right away so the host and other members show
        // up immediately instead of after the first poll interval. Not awaited:
        // the join is done, and leaving for another jam must not wait for it.
        if jam.visibility.usesServer {
            Task { await syncParticipants() }
        }
    }

    // MARK: Timers

    private func startTimers(useServer: Bool) {
        stopTimers()
        statusTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                // Always pull the freshest BAC from shared UserDefaults (written by
                // SessionViewModel.recalculate() every 30 s). onChange(of: currentBAC) in
                // HomeView only fires when the value changes, so we need this separate
                // sync to keep the jam participant row up-to-date between drink events.
                let latestBAC = UserDefaults.widgetShared.double(forKey: UserDefaults.keyCurrentBAC)
                if self.myCurrentBAC != latestBAC {
                    self.myCurrentBAC = latestBAC   // didSet calls updateLocalParticipant + broadcastNow
                } else {
                    self.broadcastNow()             // heartbeat: keep server / peers in sync
                }
            }
        }
        if useServer {
            // Poll often enough that a new participant appears near real-time, but
            // not so aggressively it drains battery/quota: each tick is two GETs
            // (roster + games), so 12s is ~10 req/min instead of 24 at the old 5s.
            pollTimer = Timer.scheduledTimer(withTimeInterval: 12, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    await self?.syncParticipants()
                    await self?.syncJamGames()
                }
            }
        }
    }

    private func stopTimers() {
        statusTimer?.invalidate()
        statusTimer = nil
        pollTimer?.invalidate()
        pollTimer = nil
        stopArcadePolling()
    }

    // MARK: Invitation polling
    //
    // Runs for the lifetime of the app (not gated to jam membership like
    // statusTimer/pollTimer), because an invite can arrive while the user is
    // not in a jam and not looking at the lobby. Previously invitations were
    // only fetched in JamLobbyView's .onAppear, so an invitee who didn't open
    // the lobby within the 24h (now 48h) window never saw it.

    private func startInvitationPolling() {
        invitationPollTimer?.invalidate()
        invitationPollTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.refreshInvitations()
            }
        }
        Task { await refreshInvitations() }
    }

    private func refreshInvitations() async {
        guard let userID = supabase.session?.userId, currentJam == nil else { return }
        // A failed fetch is not "no invitations": taking it for that forgot which
        // ones were announced, and the next success announced them all again.
        // An answer for an account that is no longer signed in is dropped.
        guard let fresh = try? await supabase.fetchMyJamInvitations(),
              supabase.session?.userId == userID else { return }
        invitations = fresh
        for invite in fresh where !notifiedInvitationIDs.contains(invite.id) {
            notifiedInvitationIDs.insert(invite.id)
            let host = invite.hostName.isEmpty ? "Jemand" : invite.hostName
            await NotificationService.notifyNow(
                id: "promille.jam.invite.\(invite.id.uuidString)",
                title: "\(host) laedt dich ein",
                body: "\(host) laedt dich zum Jam ein (Code: \(invite.jamCode)). Tippe zum Beitreten."
            )
        }
        let freshIDs = Set(fresh.map(\.id))
        notifiedInvitationIDs.formIntersection(freshIDs)
    }

    // MARK: Local Participant Update

    private func updateLocalParticipant() {
        guard var jam = currentJam else { return }
        let me = makeMyParticipant(type: myConnectionType)
        jam.participants.upsert(me)
        currentJam = jam
        multipeer.broadcastParticipant(me, jamID: jam.id)
    }

    // MARK: Status broadcast

    private func broadcastNow(force: Bool = false) {
        guard let jam = currentJam else { return }
        let me = makeMyParticipant(type: myConnectionType)
        multipeer.broadcastParticipant(me, jamID: jam.id)

        let now = Date()
        guard force || now.timeIntervalSince(lastBroadcastTime) >= 5 else { return }
        lastBroadcastTime = now

        if jam.visibility.usesServer {
            Task {
                try? await supabase.updateMyJamStatus(
                    jamID: jam.id,
                    bac: mySettings.shareBAC ? myCurrentBAC : nil,
                    status: mySettings.shareStatus ? myCurrentStatus : nil,
                    sosActive: mySettings.shareSOSStatus && mySOSActive
                )
            }
        }
    }

    // MARK: Proximity data received

    private func handleProximityBroadcast(_ broadcast: JamStatusBroadcast) {
        // Do not let a late broadcast resurrect someone who just left / was kicked.
        if isTombstoned(broadcast.participant.id) { return }
        if var jam = currentJam, jam.id == broadcast.jamID {
            jam.participants.upsert(broadcast.participant)   // LWW: ignores stale updates
            currentJam = jam
        } else if let idx = availableJamsNearby.firstIndex(where: { $0.id == broadcast.jamID }) {
            availableJamsNearby[idx].participants.upsert(broadcast.participant)
        }
    }

    // Note: proximity peers are intentionally NOT pruned on a staleness timer.
    // Once someone has joined the jam they stay in the list even if they walk
    // out of Bluetooth range; they are only removed on an explicit leave/kick
    // control message or, for server jams, when their row disappears.

    // MARK: Supabase sync

    private func syncParticipants() async {
        guard let jam = currentJam, jam.visibility.usesServer else { return }

        let fresh: [JamParticipant]
        do {
            fresh = try await supabase.fetchJamParticipants(jam.id)
        } catch {
            return
        }
        // From here on the jam as it is now, not the one from before the fetch:
        // after a leave meanwhile the old one would bring the jam back, and a
        // host change or a Bluetooth update would be undone.
        guard var current = currentJam, current.id == jam.id else { return }

        let myUserID = supabase.session?.userId

        // Kick detection: if we previously appeared on the server and now our
        // row is gone, the host removed us. Leave the jam locally. The host
        // never self-kicks (leaving the jam there deletes it for everyone).
        if !amHost {
            let mePresent = fresh.contains {
                $0.id == myParticipantID || ($0.userID != nil && $0.userID == myUserID)
            }
            if mePresent {
                confirmedOnServer = true
            } else if confirmedOnServer {
                leaveJam()
                return
            }
        }

        let now = Date()
        var activeParticipants: [JamParticipant] = []

        for p in fresh {
            if let uid = myUserID, p.userID == uid { continue }
            if p.id == myParticipantID { continue }
            if isTombstoned(p.id) { continue }   // recently left/kicked; do not re-add
            if now.timeIntervalSince(p.lastUpdated) > 120 { continue }
            activeParticipants.append(p)
        }

        // Keep multipeer-only peers (anonymous proximity users without a server
        // row): rebuilding purely from server rows made them flicker in and out
        // every poll cycle. They persist regardless of age so someone who walks
        // out of Bluetooth range is not dropped (removed only on leave/kick).
        let serverIDs = Set(activeParticipants.map(\.id))
        let serverUserIDs = Set(activeParticipants.compactMap(\.userID))
        for p in current.participants {
            guard p.id != myParticipantID, p.connectionType == .proximity else { continue }
            if isTombstoned(p.id) { continue }
            if serverIDs.contains(p.id) { continue }
            if let uid = p.userID, serverUserIDs.contains(uid) { continue }
            activeParticipants.append(p)
        }

        if let me = current.participants.first(where: { $0.id == myParticipantID }) {
            activeParticipants.append(me)
        }

        current.participants = activeParticipants
        currentJam = current

        // Ghost jam: if the host disappeared from the roster, elect a replacement so
        // the session keeps running (deterministic across all remaining clients).
        reconcileHostPresence()
    }

    // Pulls the server-backed mini-games (roulette draw + water leaderboard) so
    // online-only members see the same spin and times as the Bluetooth peers.
    private func syncJamGames() async {
        guard let jam = currentJam, jam.visibility.usesServer else { return }

        if let draw = try? await supabase.fetchJamRoulette(jam.id) {
            presentRoulette(draw)
        }
        if let round = try? await supabase.fetchJamArcadeRound(jam.id) {
            presentArcadeRound(round)
        }
        // The two above check the jam id themselves; scores carry none.
        if let server = try? await supabase.fetchJamWaterScores(jam.id), currentJam?.id == jam.id {
            mergeServerWaterScores(server)
        }
    }

    // The server is authoritative for members with a server row (so a reset
    // propagates to everyone), but our own freshly submitted time and any
    // Bluetooth-only proximity peers without a server row are kept. For our own
    // and BT peers we keep whichever time is BETTER (lower ms): otherwise a poll
    // that races our submit RPC would briefly overwrite a just-improved time with
    // the stale, worse server value. Mirrors the roster merge in syncParticipants.
    private func mergeServerWaterScores(_ server: [WaterScore]) {
        let proximityIDs = Set(
            (currentJam?.participants ?? [])
                .filter { $0.connectionType == .proximity }
                .map(\.id)
        )
        var byID: [UUID: WaterScore] = [:]
        for s in server { byID[s.id] = s }
        for s in waterScores where s.id == myParticipantID || proximityIDs.contains(s.id) {
            if let existing = byID[s.id] {
                if s.ms < existing.ms { byID[s.id] = s }
            } else {
                byID[s.id] = s
            }
        }
        waterScores = byID.values.sorted { $0.ms < $1.ms }
    }

    private func fetchFriendJams() async {
        guard supabase.isSignedIn else { return }
        availableJamsFromFriends = (try? await supabase.fetchFriendJams(friendCodes: friendCodes)) ?? []
    }

    // Server-only refresh of friend jams for the Friends tab banner (no
    // Bluetooth advertising/browsing). Skipped while already in a jam so the
    // active session is not disturbed.
    func refreshFriendJamsForLobby(friendCodes codes: [String]) async {
        guard currentJam == nil else { return }
        friendCodes = codes
        await fetchFriendJams()
    }

    // MARK: Self participant builder

    private func makeMyParticipant(type: JamParticipant.ConnectionType) -> JamParticipant {
        let name = supabase.myProfile?.displayName ?? UIDevice.current.name
        return JamParticipant(
            id: myParticipantID,        // stable ID prevents duplication in upsert
            userID: supabase.session?.userId,
            displayName: name,
            avatar: String(name.prefix(1)).uppercased(),
            joinedAt: myJoinedAt ?? Date(),
            connectionType: type,
            currentBAC: mySettings.shareBAC ? myCurrentBAC : nil,
            currentStatus: mySettings.shareStatus ? myCurrentStatus : nil,
            hasSOSActive: mySettings.shareSOSStatus && mySOSActive,
            lastUpdated: Date(),
            sharedSettings: mySettings
        )
    }
}
