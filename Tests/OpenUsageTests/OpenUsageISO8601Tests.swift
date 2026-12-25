import Foundation
import Testing
@testable import OpenUsage

struct OpenUsageISO8601Tests {
    @Test func parsesZuluISO() {
        let date = OpenUsageISO8601.date(from: "2099-01-01T00:00:00.000Z")
        #expect(date != nil)
    }

    @Test func normalizesMicrosecondsWithoutTimezoneLikeClaudeAPI() {
        let date = OpenUsageISO8601.date(from: "2099-01-01T00:00:00.123456")
        #expect(date != nil)
        #expect(OpenUsageISO8601.string(from: date!) == "2099-01-01T00:00:00.123Z")
    }

    @Test func normalizesSpaceSeparatedUTC() {
        let date = OpenUsageISO8601.date(from: "2099-01-01 00:00:00 UTC")
        #expect(date != nil)
    }

    /// Usage dedup keys hash the parsed timestamp, so the fast path must reproduce the formatter to the bit.
    private func expectMatchesFormatter(_ value: String) {
        let fast = OpenUsageISO8601.date(from: value)?.timeIntervalSinceReferenceDate.bitPattern
        let formatter = OpenUsageISO8601.formatterDate(from: value)?.timeIntervalSinceReferenceDate.bitPattern
        #expect(fast == formatter, "\(value.debugDescription)")
    }

    @Test func oddShapesMatchTheFormatter() {
        let stem = "2026-01-02T03:04:05"
        var values = [
            // Calendar edges, valid and not.
            "2024-02-29T00:00:00Z", "2025-02-29T00:00:00Z", "2000-02-29T12:00:00.5Z", "2100-02-29T00:00:00Z",
            "2026-02-30T00:00:00Z", "2026-04-31T00:00:00Z", "2026-00-10T00:00:00Z", "2026-13-10T00:00:00Z",
            "2026-01-00T00:00:00Z", "2026-01-32T00:00:00Z", "2026-12-31T23:59:59.999Z",
            "2026-01-01T24:00:00Z", "2026-01-01T25:00:00Z", "2026-01-01T00:60:00Z", "2026-01-01T00:00:60Z",
            "2016-12-31T23:59:60Z", "2026-01-01T00:00:61Z", "2026-01-01T00:00:60.250Z",
            "0000-01-01T00:00:00Z", "0001-01-01T00:00:00Z", "1582-10-10T00:00:00Z", "1969-12-31T23:59:59.999Z",
            "1970-01-01T00:00:00Z", "1970-01-01T00:00:00.001Z", "9999-12-31T23:59:59.999Z", "10000-01-01T00:00:00Z",
            // Zone and separator spellings.
            "2026-01-02t03:04:05Z", "2026-01-02T03:04:05z", "2026-01-02 03:04:05Z", "2026-01-02 03:04:05 UTC",
            "\(stem)+00:00", "\(stem)-07:30", "\(stem).123456+02:00", "\(stem)+0200", "\(stem)", "\(stem).123456",
            "\(stem)ZZ", "\(stem).Z", "\(stem).", "\(stem),123Z", "\(stem).12a4Z", "\(stem).123aZ", "\(stem).+12Z", "\(stem).-1Z",
            "2026/01/02T03:04:05Z", "2026-01-02T03-04-05Z", "20260102T030405Z", "+026-01-02T03:04:05Z", "2026- 1-02T03:04:05Z",
            // Whitespace, control and non-ASCII characters.
            " \(stem)Z", "\(stem)Z\n", "\t\(stem).123Z ", "\(stem) Z", "\(stem)Z\0", "\(stem).1\u{0}3Z",
            "٢٠٢٦-٠١-٠٢T٠٣:٠٤:٠٥Z", "\(stem).١٢٣Z", "２０２６-01-02T03:04:05Z", "\(stem)Z\u{301}", "\(stem)Ｚ",
            "", " ", "Z", "-", "2026", "2026-01-02", "2026-01-02Z", "not-a-date", "🙂🙂🙂🙂🙂", "é9-01-02T03:04:05Z"
        ]
        let full = "\(stem).123Z"
        values += (0...full.count).map { String(full.prefix($0)) }
        for index in full.indices {
            for replacement in ["x", "9", "/", ":", " ", "é"] {
                values.append(full.replacingCharacters(in: index...index, with: replacement))
            }
        }
        for digits in 1...40 {
            values += ["9", "0", "1"].map { "\(stem).\(String(repeating: $0, count: digits))Z" }
        }
        values.forEach(expectMatchesFormatter)
    }

    @Test func overlongFractionTruncatesInsteadOfOverflowing() throws {
        for digits in [18, 19, 20, 5_000] {
            let value = "2026-01-01T00:00:00.\(String(repeating: "9", count: digits))Z"
            let date = try #require(OpenUsageISO8601.date(from: value))
            #expect(OpenUsageISO8601.string(from: date) == "2026-01-01T00:00:00.999Z")
        }
    }

    @Test func everyMillisecondAndMonthEdgeMatchesTheFormatter() {
        func pad(_ value: Int, _ width: Int) -> String {
            String(repeating: "0", count: width - String(value).count) + String(value)
        }
        for millisecond in 0..<1000 {
            expectMatchesFormatter("2026-07-28T13:14:15.\(pad(millisecond, 3))Z")
        }
        for year in Array(1968...2040) + [2099, 2100, 2101, 2400, 9999] {
            for month in 1...12 {
                for day in [1, 28, 29, 30, 31] {
                    expectMatchesFormatter("\(year)-\(pad(month, 2))-\(pad(day, 2))T23:59:58.\(pad((year * month + day) % 1000, 3))Z")
                }
            }
        }
    }

    @Test func logTimestampShapesSkipTheFormatter() {
        for value in ["2026-02-20T14:30:00Z", "2026-02-20T14:30:00.123Z", "2026-02-20T14:30:00.123456Z"] {
            #expect(OpenUsageISO8601.canonicalUTCDate(from: value) != nil, "\(value)")
        }
    }

    @Test func bridgedStringsMatchTheFormatter() throws {
        let json = Data(#"{"a":"2026-02-20T14:30:00.123Z","b":"2026-02-20T14:30:00.12é"}"#.utf8)
        let object = try #require(try JSONSerialization.jsonObject(with: json) as? [String: Any])
        for key in ["a", "b"] { expectMatchesFormatter(try #require(object[key] as? String)) }

        // UTF-16 storage has no contiguous UTF-8 to borrow.
        let units = Array("2026-02-20T14:30:00.123Z".utf16)
        let bridged = NSString(characters: units, length: units.count) as String
        expectMatchesFormatter(bridged)
        #expect(OpenUsageISO8601.canonicalUTCDate(from: bridged) != nil)
    }
}
