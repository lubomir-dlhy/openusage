import XCTest
@testable import OpenUsage

final class JSONLLineSplittingTests: XCTestCase {
    private let newline = UInt8(ascii: "\n")

    func testLinesMatchDataSplit() {
        let samples = [
            "", "\n", "\n\n\n", "a", "a\n", "\na", "a\nb", "a\n\nb\n", "a\r\nb\r\n", "\r\n\r\n", "a\u{0}b\nc",
            "žluťoučký\nkůň\n", String(repeating: "x", count: 70_000) + "\ny"
        ]
        for sample in samples {
            let data = Data(sample.utf8)
            assertMatchesSplit(data, sample)
            for lower in 0...min(4, data.count) {
                for upper in lower...min(lower + 6, data.count) {
                    assertMatchesSplit(data[lower..<upper], "\(sample.prefix(12)) [\(lower)..<\(upper)]")
                }
                assertMatchesSplit(data[lower...], "\(sample.prefix(12)) [\(lower)...]")
            }
        }
    }

    func testFirstNewlineStaysInsideTheSlice() {
        let data = Data("a\nbc\nd\n".utf8)
        let slice = data[2..<4]

        XCTAssertNil(slice.firstNewline(from: slice.startIndex))
        XCTAssertNil(slice.firstNewline(from: slice.endIndex))
        XCTAssertEqual(data[2..<5].firstNewline(from: 2), 4)
        XCTAssertEqual(data.firstNewline(from: 2), 4)
        XCTAssertNil(Data().firstNewline(from: 0))
    }

    private func assertMatchesSplit(_ data: Data, _ label: String, line: UInt = #line) {
        let expected = data.split(separator: newline)
        let actual = data.jsonlLines()
        XCTAssertEqual(actual, expected, label, line: line)
        XCTAssertEqual(actual.map(\.startIndex), expected.map(\.startIndex), label, line: line)
    }
}
