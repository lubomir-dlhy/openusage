import XCTest
@testable import OpenUsage

@MainActor
final class LocalUsageServerTests: XCTestCase {
    private func startServer(requestTimeout: Duration) async throws -> (server: LocalUsageServer, port: UInt16) {
        let server = LocalUsageServer(port: 0, requestTimeout: requestTimeout) {
            LocalUsageAPI.State(enabledOrderedIDs: [], knownIDs: [], snapshots: [:])
        }
        server.start()
        for _ in 0..<500 {
            if let port = server.listener?.port?.rawValue, port != 0 { return (server, port) }
            try await Task.sleep(for: .milliseconds(10))
        }
        throw URLError(.cannotConnectToHost)
    }

    private func openIdleConnections(_ count: Int, port: UInt16) -> [Int32] {
        (0..<count).map { _ in
            let descriptor = socket(AF_INET, SOCK_STREAM, 0)
            var address = sockaddr_in()
            address.sin_family = sa_family_t(AF_INET)
            address.sin_port = port.bigEndian
            address.sin_addr.s_addr = inet_addr("127.0.0.1")
            let result = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            XCTAssertEqual(result, 0)
            return descriptor
        }
    }

    private func status(port: UInt16) async throws -> Int? {
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let (_, response) = try await session.data(from: XCTUnwrap(URL(string: "http://127.0.0.1:\(port)/v1/usage")))
        return (response as? HTTPURLResponse)?.statusCode
    }

    func testIdleConnectionsReleaseTheirSlots() async throws {
        let (server, port) = try await startServer(requestTimeout: .seconds(1))
        let idle = openIdleConnections(16, port: port)
        defer { idle.forEach { close($0) } }
        let whileFull = try await status(port: port)
        XCTAssertEqual(whileFull, 503)

        var latest: Int?
        for _ in 0..<100 where latest != 200 {
            try await Task.sleep(for: .milliseconds(50))
            latest = try? await status(port: port)
        }
        XCTAssertEqual(latest, 200)
        withExtendedLifetime(server) {}
    }

    func testUnfinishedRequestReleasesItsSlot() async throws {
        let (server, port) = try await startServer(requestTimeout: .milliseconds(200))
        let idle = openIdleConnections(16, port: port)
        defer { idle.forEach { close($0) } }
        for descriptor in idle { XCTAssertEqual(write(descriptor, "GET /", 5), 5) }

        var latest: Int?
        for _ in 0..<100 where latest != 200 {
            try await Task.sleep(for: .milliseconds(50))
            latest = try? await status(port: port)
        }
        XCTAssertEqual(latest, 200)
        withExtendedLifetime(server) {}
    }
}
