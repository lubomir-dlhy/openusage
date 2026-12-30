import XCTest
@testable import OpenUsage

@MainActor
final class UsageReaderTests: XCTestCase {
    private final class StubProvider: ProviderRuntime {
        let provider: Provider
        var widgetDescriptors: [WidgetDescriptor] {
            [WidgetDescriptor.percent(id: "\(provider.id).weekly", provider: provider, title: "Weekly")
                .exportingLimit("weekly", unit: "percent")]
        }
        var refreshCount = 0
        var refreshError: String?
        var refreshedAt = Date()
        var beforeAnswering: (() async -> Void)?

        init(id: String = "stub") {
            self.provider = Provider(id: id, displayName: id.capitalized, icon: .providerMark(id))
        }

        func hasLocalCredentials() async -> Bool { true }

        func refresh() async -> ProviderSnapshot {
            refreshCount += 1
            await beforeAnswering?()
            if let refreshError {
                return .error(provider: provider, message: refreshError)
            }
            return ProviderSnapshot(
                providerID: provider.id,
                displayName: provider.displayName,
                lines: [.progress(label: "Weekly", used: 20, limit: 100, format: .percent)],
                refreshedAt: refreshedAt
            )
        }
    }

    private func defaults() -> UserDefaults {
        let suite = "UsageReaderTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    func testReadsSharedSnapshotCacheWithoutRefreshing() async throws {
        let defaults = defaults()
        let provider = StubProvider()
        ProviderSnapshotCache(userDefaults: defaults).store(await provider.refresh())
        provider.refreshCount = 0

        let result = try await UsageReader(userDefaults: defaults, providers: [provider]).read(providerID: "stub")
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: result.data) as? [String: Any])

        XCTAssertNotNil((object["providers"] as? [String: Any])?["stub"])
        XCTAssertEqual(provider.refreshCount, 0)
        XCTAssertTrue(result.warnings.isEmpty)
    }

    /// The CLI prints limits only, so a card whose history file is gone is still a fresh cache hit.
    func testFreshCacheWithHistoryInFilesIsServedWithoutRefreshing() async throws {
        let defaults = defaults()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let provider = StubProvider()
        var snapshot = await provider.refresh()
        snapshot.usageHistory = ProviderUsageHistory(
            series: DailyUsageSeries(daily: [DailyUsageEntry(date: "2026-05-01", totalTokens: 1)])
        )
        ProviderSnapshotCache(userDefaults: defaults, historyDirectory: directory).store(snapshot)
        provider.refreshCount = 0
        let reader = UsageReader(userDefaults: defaults, historyDirectory: directory, providers: [provider])

        let result = try await reader.read()
        XCTAssertEqual(provider.refreshCount, 0)
        try FileManager.default.removeItem(at: directory)
        let withoutFiles = try await reader.read()
        XCTAssertEqual(provider.refreshCount, 0)
        let providers = try [result, withoutFiles].map {
            try XCTUnwrap(JSONSerialization.jsonObject(with: $0.data) as? NSDictionary)["providers"] as? NSDictionary
        }
        XCTAssertNotNil(providers[0]?["stub"])
        XCTAssertEqual(providers[0], providers[1])

        snapshot.refreshedAt = Date().addingTimeInterval(-RefreshSetting.interval - 1)
        ProviderSnapshotCache(userDefaults: defaults, historyDirectory: directory).store(snapshot)
        _ = try await reader.read()
        XCTAssertEqual(provider.refreshCount, 1, "old data must never pass as fresh")
    }

    func testForceUsesSharedProviderAndStoresResult() async throws {
        let defaults = defaults()
        let provider = StubProvider()
        let reader = UsageReader(userDefaults: defaults, providers: [provider])

        let result = try await reader.read(providerID: "stub", force: true)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: result.data) as? [String: Any])
        let cached = ProviderSnapshotCache(userDefaults: defaults).loadSnapshots(providerIDs: ["stub"])

        XCTAssertEqual(provider.refreshCount, 1)
        XCTAssertNotNil((object["providers"] as? [String: Any])?["stub"])
        XCTAssertEqual(cached["stub"]?.line(label: "Weekly"), .progress(
            label: "Weekly", used: 20, limit: 100, format: .percent
        ))
    }

    func testRefreshAllPersistsSnapshotsBeforeOneShotReaderReturns() async throws {
        let defaults = defaults()
        defaults.set(["alpha", "beta"], forKey: "openusage.enabledProviders.v1")
        let providers = [StubProvider(id: "alpha"), StubProvider(id: "beta")]

        _ = try await UsageReader(userDefaults: defaults, providers: providers).read(force: true)

        let persisted = ProviderSnapshotCache(userDefaults: defaults).loadSnapshots(providerIDs: ["alpha", "beta"])
        XCTAssertEqual(Set(persisted.keys), Set(["alpha", "beta"]))
    }

    func testStalePersistedSnapshotRefreshesBeforeReading() async throws {
        let defaults = defaults()
        let provider = StubProvider()
        provider.refreshedAt = Date().addingTimeInterval(-RefreshSetting.interval - 1)
        ProviderSnapshotCache(userDefaults: defaults).store(await provider.refresh())
        provider.refreshCount = 0
        provider.refreshedAt = Date()

        let result = try await UsageReader(userDefaults: defaults, providers: [provider]).read(providerID: "stub")
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: result.data) as? [String: Any])

        XCTAssertNotNil((object["providers"] as? [String: Any])?["stub"])
        XCTAssertEqual(provider.refreshCount, 1)
    }

    func testForcedProviderReadRefreshesOnlyRequestedProvider() async throws {
        let defaults = defaults()
        let requested = StubProvider(id: "requested")
        let other = StubProvider(id: "other")

        _ = try await UsageReader(userDefaults: defaults, providers: [requested, other])
            .read(providerID: "requested", force: true)

        XCTAssertEqual(requested.refreshCount, 1)
        XCTAssertEqual(other.refreshCount, 0)
    }

    func testAccountsOfOneFamilyRefreshTogether() async throws {
        let accounts = ["claude", "claude@00000001", "claude@00000002"].map(StubProvider.init(id:))
        let other = StubProvider(id: "codex")
        var waiting = 0, mostWaiting = 0
        for account in accounts {
            account.beforeAnswering = {
                waiting += 1
                mostWaiting = max(mostWaiting, waiting)
                try? await Task.sleep(for: .milliseconds(100))
                waiting -= 1
            }
        }
        accounts[1].refreshError = "Not logged in"

        let result = try await UsageReader(userDefaults: defaults(), providers: accounts + [other])
            .read(providerID: "claude", force: true)

        XCTAssertEqual(mostWaiting, 3)
        XCTAssertEqual(accounts.map(\.refreshCount), [1, 1, 1])
        XCTAssertEqual(other.refreshCount, 0)
        XCTAssertEqual(result.warnings, ["claude@00000001: Not logged in"])
    }

    func testUnknownProviderFailsBeforeRefresh() async {
        let defaults = defaults()
        let provider = StubProvider()

        do {
            _ = try await UsageReader(userDefaults: defaults, providers: [provider]).read(providerID: "missing", force: true)
            XCTFail("Expected unknown provider error")
        } catch UsageReaderError.unknownProvider(let providerID) {
            XCTAssertEqual(providerID, "missing")
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        XCTAssertEqual(provider.refreshCount, 0)
    }

    func testFailedForceWithoutCacheReturnsMachineReadableError() async throws {
        let defaults = defaults()
        let provider = StubProvider()
        provider.refreshError = "Not logged in"

        let result = try await UsageReader(userDefaults: defaults, providers: [provider])
            .read(providerID: "stub", force: true)
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: result.data) as? [String: Any])
        let errors = try XCTUnwrap(root["errors"] as? [[String: Any]])

        XCTAssertEqual(result.warnings, ["stub: Not logged in"])
        XCTAssertEqual(errors.first?["providerId"] as? String, "stub")
        XCTAssertEqual(errors.first?["message"] as? String, "Not logged in")
    }
}
