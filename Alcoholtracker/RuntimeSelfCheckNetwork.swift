import Foundation
import SwiftData

// MARK: - Network race checks
//
// Runs the real sync services against a fake Supabase (SupabaseStub) and
// changes the app's state while a request is still on its way: the moment where
// a token, a queued BAC or a drink used to get lost.

extension RuntimeSelfCheck {

    @MainActor
    static func networkRaces() async -> [(name: String, got: Int, expected: Int)] {
        let supabase = SupabaseService()
        // Signing in below replaces the stored session, so never on a device
        // that has a real one.
        guard supabase.isConfigured, !supabase.isSignedIn else {
            print("SELFCHECK SKIP networkRaces no Supabase config, or an account is signed in")
            return []
        }

        // The history sync writes these; put back at the end.
        let keys = ["history.lastSyncedUserId", "history.didInitialSync", "history.pendingProfileRestore",
                    "history.drinksFingerprint", "history.notesFingerprint", "hangoverLog_v1"]
        let saved = keys.map { UserDefaults.standard.object(forKey: $0) }
        keys.forEach { UserDefaults.standard.removeObject(forKey: $0) }
        URLProtocol.registerClass(SupabaseStub.self)
        defer {
            URLProtocol.unregisterClass(SupabaseStub.self)
            for (key, value) in zip(keys, saved) { UserDefaults.standard.set(value, forKey: key) }
        }

        var results: [(name: String, got: Int, expected: Int)] = []
        let refresh = "POST /auth/v1/token?grant_type=refresh_token"

        func signIn(tokenLifetime: Int) async {
            SupabaseStub.reset(tokenLifetime: tokenLifetime)
            try? await supabase.signIn(email: "selfcheck@example.invalid", password: "selfcheck")
            // From here on every refresh returns a token that lasts.
            SupabaseStub.reset(tokenLifetime: 3600)
        }

        // 1) Parallel calls with an expired token share one refresh.
        await signIn(tokenLifetime: 0)
        let callers = (0..<5).map { _ in Task { try? await supabase.syncMyProfile() } }
        for caller in callers { _ = await caller.value }
        results.append(("refresh_sharedByParallelCalls", SupabaseStub.count(refresh), 1))

        // 2) A caller cancelled during the refresh does not lose the new token.
        await signIn(tokenLifetime: 0)
        let cancelled = Task { try? await supabase.syncMyProfile() }
        await until { SupabaseStub.count(refresh) == 1 }
        cancelled.cancel()
        _ = await cancelled.value
        let lasts = (supabase.session?.expiresAt ?? 0) > Date().timeIntervalSince1970 + 1800
        results.append(("refresh_survivesCancelledCaller", lasts ? 1 : 0, 1))

        // 3) Signing out during a refresh stays signed out.
        await signIn(tokenLifetime: 0)
        let late = Task { try? await supabase.syncMyProfile() }
        await until { SupabaseStub.count(refresh) == 1 }
        await supabase.signOut()
        _ = await late.value
        results.append(("refresh_ignoredAfterSignOut", supabase.isSignedIn ? 1 : 0, 0))

        // 4) A queued BAC dropped while it is being sent (which then fails).
        //    Touching the deleted entry afterwards would crash before SUMMARY.
        await signIn(tokenLifetime: 3600)
        UserDefaults.standard.set(SupabaseStub.userID, forKey: "history.lastSyncedUserId")
        let store = PersistenceController(inMemory: true).container
        keptStores.append(store)
        let queue = OfflineSyncService(modelContext: store.mainContext, supabase: supabase)
        queue.enqueueBACPublish(bac: 0.4, eliminationRate: 0.15)
        results.append(("queue_holdsUnsentBAC", queue.pendingCount, 1))
        let replay = Task { await queue.syncAll() }
        await until { SupabaseStub.count("PATCH /rest/v1/profiles") == 1 }
        queue.discardQueuedBAC()
        await replay.value
        // The queue's own network monitor may have started the sync instead.
        await until { !queue.isSyncing }
        results.append(("queue_discardedWhileSending", queue.pendingCount, 0))

        // 5) One drink deleted and one logged while the history sync waits: no
        //    crash on the deleted one, and the next sync uploads the new one.
        UserDefaults.standard.set(true, forKey: "history.didInitialSync")
        let history = HistorySyncService(modelContext: store.mainContext, supabase: supabase)
        func drink(minutesAgo: Double) -> Drink {
            Drink.from(
                template: DrinkTemplate(name: "selfcheck-sync", category: .beer, volume: 500, abv: 5, calories: 215),
                timestamp: Date().addingTimeInterval(-minutesAgo * 60))
        }
        let first = drink(minutesAgo: 60)
        store.mainContext.insert(first)
        store.mainContext.saveLogged()
        let sync = Task { await history.sync() }
        await until { SupabaseStub.count("GET /rest/v1/drink_history") == 1 }
        store.mainContext.delete(first)
        store.mainContext.insert(drink(minutesAgo: 1))
        store.mainContext.saveLogged()
        await sync.value
        results.append(("history_firstSyncUploads", SupabaseStub.count("POST /rest/v1/drink_history"), 1))
        await history.sync()
        results.append(("history_changeDuringSyncUploadedNext", SupabaseStub.count("POST /rest/v1/drink_history"), 2))

        // 6) Asking for invitations renews an expired token by itself.
        await signIn(tokenLifetime: 0)
        _ = try? await supabase.fetchMyJamInvitations()
        results.append(("invitations_renewToken", SupabaseStub.count(refresh), 1))

        // 7) A second join while the first waits is refused; the next one after
        //    it may try again. No jam has this code, so none is ever joined.
        let jams = JamService(supabase: supabase)
        let lookup = "POST /rest/v1/rpc/jam_by_code"
        let joins = (0..<2).map { _ in Task { try? await jams.joinJamByCode("SELFCHECK") } }
        for join in joins { _ = await join.value }
        results.append(("jam_secondJoinRefused", SupabaseStub.count(lookup), 1))
        try? await jams.joinJamByCode("SELFCHECK")
        results.append(("jam_joinAfterFailedOne", SupabaseStub.count(lookup), 2))

        // 8) Invitations are gone for the next account as soon as one signs out.
        jams.invitations = [PendingJamInvite(
            id: UUID(), inviterCode: "", jamID: UUID(), jamCode: "SELFCHECK", hostName: "", createdAt: Date())]
        results.append(("invitations_shownToTheirAccount", jams.invitations.count, 1))
        await supabase.signOut()
        results.append(("invitations_hiddenAfterSignOut", jams.invitations.count, 0))

        // 9) Morning answers written from several threads at once are all kept.
        // @Sendable: runs off the main actor.
        UserDefaults.standard.removeObject(forKey: "hangoverLog_v1")
        DispatchQueue.concurrentPerform(iterations: 40) { @Sendable index in
            HangoverLog.record(.fit, dayKey: "selfcheck-\(index)")
        }
        results.append(("hangover_parallelAnswersKept", HangoverLog.allEntries.count, 40))
        return results
    }

    /// Waits for `done`, at most about 5 s; the check after it then fails.
    @MainActor
    private static func until(_ done: () -> Bool) async {
        for _ in 0..<250 {
            if done() { return }
            try? await Task.sleep(for: .milliseconds(20))
        }
    }
}

// MARK: - SupabaseStub

/// Answers every Supabase call in this process, so the checks send nothing.
/// The requests the checks interrupt take half a second, the rest is quick.
// nonisolated: URLSession calls it on its own threads.
private nonisolated final class SupabaseStub: URLProtocol {

    static let userID = "00000000-0000-0000-0000-000000000001"

    // Guarded by `lock`.
    nonisolated(unsafe) private static var calls: [String] = []
    nonisolated(unsafe) private static var tokenLifetime = 3600
    nonisolated(unsafe) private static var answered = 0
    private static let lock = NSLock()

    private var reply: DispatchWorkItem?

    static func reset(tokenLifetime lifetime: Int) {
        lock.withLock {
            calls = []
            tokenLifetime = lifetime
        }
    }

    /// Calls since the last reset, matched as "METHOD /path?query" from the start.
    static func count(_ call: String) -> Int {
        lock.withLock { calls.filter { $0.hasPrefix(call) }.count }
    }

    override class func canInit(with request: URLRequest) -> Bool {
        let path = request.url?.path ?? ""
        return path.hasPrefix("/auth/v1/") || path.hasPrefix("/rest/v1/")
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let call = "\(request.httpMethod ?? "GET") \(url.path)" + (url.query.map { "?\($0)" } ?? "")
        let (number, lifetime) = Self.lock.withLock { () -> (Int, Int) in
            Self.calls.append(call)
            Self.answered += 1
            return (Self.answered, Self.tokenLifetime)
        }

        // A new refresh token every time, like the real server.
        let body = url.path == "/auth/v1/token"
            ? "{\"access_token\":\"a\(number)\",\"refresh_token\":\"r\(number)\",\"expires_in\":\(lifetime),\"user\":{\"id\":\"\(Self.userID)\"}}"
            : "[]"
        let fails = call.hasPrefix("PATCH")
        let slow = fails || call.contains("refresh_token") || call.hasPrefix("GET /rest/v1/drink_history")

        let item = DispatchWorkItem { [self] in
            guard let response = HTTPURLResponse(
                url: url, statusCode: fails ? 500 : 200, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json"]) else { return }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
        reply = item
        DispatchQueue.global().asyncAfter(deadline: .now() + (slow ? 0.5 : 0.02), execute: item)
    }

    override func stopLoading() {
        reply?.cancel()
        reply = nil
    }
}
