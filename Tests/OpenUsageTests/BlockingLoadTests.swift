import XCTest
@testable import OpenUsage

final class BlockingLoadTests: XCTestCase {
    /// More loads than the Mac has cores stay blocked, the way they do behind unanswered Keychain
    /// popups. All of them must still start, and Swift's shared pool must stay free for other work.
    func testBlockedLoadsDoNotHoldUpEachOtherOrSharedWork() async {
        let count = ProcessInfo.processInfo.activeProcessorCount + 4
        let release = DispatchSemaphore(value: 0)
        let allStarted = expectation(description: "every load started")
        allStarted.expectedFulfillmentCount = count
        let loads = (0..<count).map { index in
            Task {
                await loadOffMainActor {
                    allStarted.fulfill()
                    release.wait()
                    return index
                }
            }
        }
        await fulfillment(of: [allStarted], timeout: 5)

        let sharedWork = expectation(description: "shared pool stays free")
        Task.detached(priority: .utility) { sharedWork.fulfill() }
        await fulfillment(of: [sharedWork], timeout: 5)

        for _ in loads { release.signal() }
        var results: [Int] = []
        for load in loads { results.append(await load.value) }
        XCTAssertEqual(results, Array(0..<count))
    }

    func testThrowingLoadRunsOffTheMainThreadAndKeepsItsError() async throws {
        let ranOnMain = try await loadOffMainActor { () throws -> Bool in Thread.isMainThread }
        XCTAssertFalse(ranOnMain)
        do {
            try await loadOffMainActor { () throws -> Void in throw KeychainError.readFailed("denied") }
            XCTFail("The load's error must reach the caller")
        } catch {
            XCTAssertEqual(error.localizedDescription, "denied")
        }
    }
}
