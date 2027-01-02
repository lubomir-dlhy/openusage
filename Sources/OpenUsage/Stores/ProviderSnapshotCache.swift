import Foundation
import os

struct ProviderSnapshotCache {
    private struct Payload: Codable {
        var snapshots: [String: ProviderSnapshot]
        /// Card id → the account identity key that produced the stored snapshot. A sidecar map rather
        /// than a field on `ProviderSnapshot` because that model is serialized verbatim to the local
        /// HTTP API (`LocalUsageAPI`) — the stamp is cache bookkeeping, not wire data. Absent for
        /// providers without an account identity (everything outside the claude/codex families).
        var producedByIdentityKeys: [String: String]
        /// Card id → the file holding that card's `usageHistory`, which the stored blob then leaves out.
        /// Optional so blobs from builds without it still load; those builds ignore it.
        var historyFiles: [String: String]?
    }

    /// In-memory mirror of the persisted blob. Reads (`snapshot`, `loadSnapshots`, and the read inside
    /// `store`) hit this instead of re-decoding the whole all-providers JSON from `UserDefaults` on
    /// every call — a refresh pass otherwise paid O(N) full decodes (plus O(N) encodes) per pass on the
    /// MainActor. Full loads decode once per cache instance (first access); writes update the
    /// mirror and persist through. Lock-backed so the value-type cache memoizes across calls and stays
    /// safe to share.
    private let memo = OSAllocatedUnfairLock<Payload?>(initialState: nil)

    /// Provider IDs whose snapshot was written by `store` *during this cache instance's lifetime* (i.e.
    /// this running session). The freshness gate (`snapshot(providerID:)`) trusts a snapshot only when
    /// its provider is in here — so a snapshot loaded from disk on launch is shown (via `loadSnapshots`)
    /// but never counts as fresh, forcing one refresh on the first post-launch pass. Lock-backed for the
    /// same reason as `memo`: the value-type cache shares it across copies and stays safe. See #697.
    private let sessionWrites = OSAllocatedUnfairLock<Set<String>>(initialState: [])
    private let hasDeferredWrites = OSAllocatedUnfairLock<Bool>(initialState: false)
    /// The history files named by the blob this instance last loaded or stored.
    private let namedHistoryFiles = OSAllocatedUnfairLock<Set<String>>(initialState: [])

    private let userDefaults: UserDefaults
    private let storageKey: String
    private let historyFiles: SnapshotHistoryFiles?
    /// A snapshot written this session stays fresh for exactly one refresh interval, then expires so the
    /// periodic loop refetches on schedule. A snapshot loaded from a *previous* session (off disk) is never
    /// fresh regardless of its `refreshedAt` — see `sessionWrites`. Tests inject a fixed TTL for a
    /// deterministic freshness window.
    private let ttl: TimeInterval
    /// The menu-bar app deliberately refreshes once per launch, even when its persisted snapshot is
    /// young. A one-shot reader has no meaningful session, so it opts into timestamp-only freshness.
    private let allowsPersistedFreshness: Bool
    private let now: () -> Date
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(
        userDefaults: UserDefaults = .standard,
        // v3: spend / Codex credits / rate-limit-resets rows moved from `.text` (a parsed display string)
        // to `.values` (raw numbers). Bumping the key drops pre-upgrade caches so the new `.values`-based
        // widgets never try to resolve a stale `.text` line — which would misread the fused string
        // (tokens tile showing the dollar amount, combined dropping tokens) until the first refresh.
        // v4/v5: `.values` rows gained Codex reset-credit expiry data — v4 carried a single `resetsAt`,
        // v5 replaced it with an `expiriesAt` list (one per available credit, shown in the row's
        // tooltip). Old payloads decode cleanly (the absent key → empty list), but the bump refetches
        // once so the expiries show immediately on upgrade instead of after the cached snapshot expires.
        // v6: `.values` rows gained `unknownModels` (Cursor spend tiles list the unpriced models behind a
        // warning triangle). Same story — old payloads decode with an empty list, the bump just refetches
        // once so the warning shows immediately instead of after the cached snapshot expires.
        // v7: spend `.values` rows gained `modelBreakdown` for the per-model hover panel. Old payloads
        // decode cleanly without it, but the bump fetches fresh snapshots so hover panels appear right away.
        // v8: provider snapshots gained normalized daily history for iCloud aggregation. Refetch on
        // upgrade so enabling sync can publish a complete first document immediately.
        // v9: entries gained a `producedByIdentityKeys` sidecar (which account produced each snapshot),
        // so a launch after an account swap at the same home can discard the previous account's cached
        // limits/plan instead of painting them under the new account's card. Refetch on upgrade so every
        // retained entry carries a stamp from its first write.
        // v10: renewals gained a status (renews / ends / plan change) and Claude stopped projecting one,
        // so pre-upgrade entries would show a stale Claude date or fail to decode the renewal.
        storageKey: String = "openusage.providerSnapshots.v10",
        historyDirectory: URL? = nil,
        ttl: TimeInterval = RefreshSetting.interval,
        allowsPersistedFreshness: Bool = false,
        now: @escaping () -> Date = Date.init
    ) {
        self.userDefaults = userDefaults
        self.storageKey = storageKey
        self.historyFiles = historyDirectory.map(SnapshotHistoryFiles.init)
        self.ttl = ttl
        self.allowsPersistedFreshness = allowsPersistedFreshness
        self.now = now
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    /// Earlier builds left their blob behind on every key change, and macOS rewrites the whole
    /// preferences file, dead blobs included, whenever any setting is saved.
    static func removeObsoleteBlobs(from defaults: UserDefaults = .standard) {
        for version in 2...9 {
            let key = "openusage.providerSnapshots.v\(version)"
            if defaults.object(forKey: key) != nil { defaults.removeObject(forKey: key) }
        }
    }

    /// Every stored snapshot for the given providers, including expired ones. Display uses this
    /// (stale-while-revalidate: last-known values keep showing while a refresh runs); refresh gating
    /// still goes through the TTL-checked `snapshot(providerID:)`.
    func loadSnapshots(providerIDs: [String]) -> [String: ProviderSnapshot] {
        let providerIDSet = Set(providerIDs)
        let loaded = loadPayload().snapshots.filter { providerID, _ in
            providerIDSet.contains(providerID)
        }
        AppLog.debug(.cache, "loaded \(loaded.count) snapshots from disk")
        return loaded
    }

    func snapshot(providerID: String) -> ProviderSnapshot? {
        freshSnapshot(providerID: providerID, in: loadPayload())
    }

    private func freshSnapshot(providerID: String, in payload: Payload) -> ProviderSnapshot? {
        guard let snapshot = payload.snapshots[providerID] else { return nil }
        // Freshness has two requirements, and disk age alone is not enough: the snapshot must have been
        // written *this session* AND still be within TTL. A snapshot served from a previous session's
        // persisted blob is shown for instant paint but never gates a refresh, so every launch refetches
        // promptly instead of waiting out the previous session's remaining interval (#697).
        let writtenThisSession = sessionWrites.withLock { $0.contains(providerID) }
        let age = now().timeIntervalSince(snapshot.refreshedAt)
        let trusted = allowsPersistedFreshness || writtenThisSession
        let fresh = trusted && age < ttl
        let reason = !trusted ? "stale (not written this session)"
            : fresh ? "fresh" : "stale"
        AppLog.debug(.cache, "\(providerID) staleness \(Int(age))s vs ttl \(Int(ttl))s -> \(reason)")
        return fresh ? snapshot : nil
    }

    /// `producedByIdentityKey` is the account identity that produced this snapshot (the card's identity
    /// at write time); `nil` for providers without account identity, or when the identity is unresolved.
    func store(_ snapshot: ProviderSnapshot, producedByIdentityKey: String? = nil, persist: Bool = true) {
        guard !snapshot.lines.contains(where: \.isError) else {
            AppLog.debug(.cache, "skip write \(snapshot.providerID) (error snapshot)")
            return
        }
        AppLog.debug(.cache, "write \(snapshot.providerID)")
        // Mark this provider as written *this session* so its snapshot now satisfies the freshness gate
        // (a launch-loaded snapshot never does — see `sessionWrites`).
        sessionWrites.withLock { $0.insert(snapshot.providerID) }
        var payload = loadPayload()
        if payload.snapshots[snapshot.providerID]?.usageHistory != snapshot.usageHistory {
            payload.historyFiles?[snapshot.providerID] = nil
        }
        payload.snapshots[snapshot.providerID] = snapshot
        // Stamp (or clear) the producing account alongside the entry. A nil identity must *clear* any
        // prior stamp rather than keep it: the new snapshot is unattributable, and leaving the old
        // account's stamp would falsely bless it at the next launch's identity check.
        payload.producedByIdentityKeys[snapshot.providerID] = producedByIdentityKey
        if persist {
            save(payload)
        } else {
            let updated = payload
            memo.withLock { $0 = updated }
            hasDeferredWrites.withLock { $0 = true }
        }
    }

    /// Forgets a card whose account was removed or replaced.
    func remove(providerID: String) {
        _ = sessionWrites.withLock { $0.remove(providerID) }
        var payload = loadPayload()
        guard payload.snapshots.removeValue(forKey: providerID) != nil else { return }
        payload.producedByIdentityKeys[providerID] = nil
        save(payload)
    }

    func persistPending() {
        guard hasDeferredWrites.withLock({ pending in
            defer { pending = false }
            return pending
        }) else { return }
        save(loadPayload())
    }

    /// The account identity stamped when this provider's entry was stored, or `nil` when the entry is
    /// absent or was written without one. Launch filtering compares this against the card's current
    /// identity before showing a cached snapshot for an account-aware card (see `WidgetDataStore.init`).
    func producedByIdentityKey(providerID: String) -> String? {
        loadPayload().producedByIdentityKeys[providerID]
    }

    /// Whether this provider's stored entry cannot be attributed to `currentIdentityKey`: the entry
    /// exists, the card's current identity is known, and the stamp is missing or names another
    /// account. Every read path must treat such an entry as absent — the launch paint filter
    /// (`WidgetDataStore.init`), the refresh cache-hit gate (`WidgetDataStore.refresh`), and the
    /// one-shot CLI's persisted-freshness reads (`UsageReader`) — or a swap at the same home would
    /// serve the previous account's data. `false` when the identity is unresolved (`nil`): an
    /// unverifiable entry keeps painting exactly as it did before account stamps existed.
    func hasStaleAccountStamp(providerID: String, currentIdentityKey: String?) -> Bool {
        guard let currentIdentityKey else { return false }
        return hasStaleAccountStamp(providerID: providerID, currentIdentityKey: currentIdentityKey, in: loadPayload())
    }

    private func hasStaleAccountStamp(providerID: String, currentIdentityKey: String, in payload: Payload) -> Bool {
        guard payload.snapshots[providerID] != nil else { return false }
        return payload.producedByIdentityKeys[providerID] != currentIdentityKey
    }

    /// The CLI needs a fresh, attributable snapshot for every requested card or it must refresh.
    /// Its read-only probe never opens daily history files. Keep that partial payload out of the
    /// write-through mirror so a later store cannot discard another card's history.
    func freshLimitsSnapshots(
        providerIDs: [String], identityKeys: [String: String], cacheOnly: Bool
    ) -> [String: ProviderSnapshot]? {
        let payload = loadPayload(includingHistory: !cacheOnly)
        var snapshots: [String: ProviderSnapshot] = [:]
        for id in providerIDs {
            if let key = identityKeys[id], hasStaleAccountStamp(providerID: id, currentIdentityKey: key, in: payload) {
                return nil
            }
            guard let snapshot = freshSnapshot(providerID: id, in: payload) else { return nil }
            snapshots[id] = snapshot
        }
        return snapshots
    }

    private func loadPayload(includingHistory: Bool = true) -> Payload {
        if let mirror = memo.withLock({ $0 }) { return mirror }
        guard includingHistory else { return decodeStoredPayload() }
        // First access only: decode the persisted blob once, then mirror it. (Decoding outside the
        // lock keeps `self` out of the `@Sendable` closure; cache access is MainActor-serialized in
        // production, so the worst a race could do is decode twice into the same value — harmless.)
        let loaded = loadingHistory(decodeStoredPayload())
        memo.withLock { $0 = loaded }
        return loaded
    }

    private func decodeStoredPayload() -> Payload {
        // No stored data is the legitimate first-launch / cleared-cache case — recover to empty
        // silently. Data present but undecodable is a real problem (post-upgrade schema drift, a
        // half-written blob, a manual `defaults` edit): fail loudly, then recover to empty. A silent
        // drop here empties ALL providers' caches at once and feeds the refresh storm. Mirrors the
        // loud `save` path above. Only full reads populate the mirror.
        guard let data = userDefaults.data(forKey: storageKey) else {
            return Payload(snapshots: [:], producedByIdentityKeys: [:])
        }
        do {
            return try decoder.decode(Payload.self, from: data)
        } catch {
            AppLog.warn(.cache, "cache decode failed, dropping stored snapshots: \(error.localizedDescription)")
            return Payload(snapshots: [:], producedByIdentityKeys: [:])
        }
    }

    /// A lost or damaged file costs only that card's history until its next refresh; its limits stay.
    private func loadingHistory(_ stored: Payload) -> Payload {
        guard let names = stored.historyFiles else { return stored }
        namedHistoryFiles.withLock { $0 = Set(names.values) }
        var payload = stored
        for (providerID, name) in names {
            do {
                guard let historyFiles else { throw CocoaError(.fileReadNoSuchFile) }
                payload.snapshots[providerID]?.usageHistory = try historyFiles.read(name)
            } catch {
                payload.historyFiles?[providerID] = nil
                AppLog.warn(.cache, "\(providerID) cached history unreadable: \(error.localizedDescription)")
            }
        }
        return payload
    }

    /// Writes the histories that have no file yet and returns the blob without the ones that do. A
    /// history whose file can't be written stays in the blob.
    private func movingHistoryToFiles(_ payload: inout Payload) -> Payload {
        guard let historyFiles else { return payload }
        let previous = payload.historyFiles ?? [:]
        var names: [String: String] = [:]
        var slim = payload
        for (providerID, snapshot) in payload.snapshots {
            guard let history = snapshot.usageHistory else { continue }
            do {
                if let name = previous[providerID], historyFiles.contains(name) {
                    names[providerID] = name
                } else {
                    names[providerID] = try historyFiles.write(history)
                }
                slim.snapshots[providerID]?.usageHistory = nil
            } catch {
                AppLog.warn(.cache, "\(providerID) history file not written: \(error.localizedDescription)")
            }
        }
        payload.historyFiles = names
        slim.historyFiles = names
        return slim
    }

    private func cleanUpHistoryFiles(keeping names: Set<String>) {
        guard let historyFiles else { return }
        let previous = namedHistoryFiles.withLock { named in
            defer { named = names }
            return named
        }
        guard previous != names else { return }
        previous.subtracting(names).forEach(historyFiles.retire)
        historyFiles.removeUnused(keeping: names)
    }

    private func save(_ updated: Payload) {
        var payload = updated
        let slim = movingHistoryToFiles(&payload)
        // Update the in-memory mirror first so subsequent reads see this write even if the encode
        // below fails (the running session stays correct; only persistence is best-effort).
        let current = payload
        memo.withLock { $0 = current }
        // Fail loudly: a swallowed encode error would silently drop a snapshot from the persisted
        // cache. No behavior change (the write is still best-effort), but the failure is now visible.
        do {
            let data = try encoder.encode(slim)
            userDefaults.set(data, forKey: storageKey)
            cleanUpHistoryFiles(keeping: Set((slim.historyFiles ?? [:]).values))
        } catch {
            AppLog.warn(.cache, "encode failed, snapshot not persisted: \(error.localizedDescription)")
        }
    }
}
