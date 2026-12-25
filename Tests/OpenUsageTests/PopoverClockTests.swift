import AppKit
import SwiftUI
import XCTest
@testable import OpenUsage

@MainActor
final class PopoverClockTests: XCTestCase {
    private final class Counter { var dates: [Date] = [] }

    private struct Clock: View {
        let transparency: PopoverTransparencyStore
        let counter: Counter

        var body: some View {
            PopoverClock(interval: 0.02) { date in
                let _ = counter.dates.append(date)
                Text(date.formatted())
            }
            .environment(\.popoverIsVisible, transparency.popoverShown)
        }
    }

    func testClockTicksOnlyWhileThePopoverIsOpen() throws {
        let suite = "PopoverClockTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let transparency = PopoverTransparencyStore(defaults: defaults), counter = Counter()
        let window = NSWindow(contentRect: .init(x: -20_000, y: -20_000, width: 200, height: 50),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Clock(transparency: transparency, counter: counter))
        defer { window.contentView = nil }
        func ticks() -> Int {
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            let before = counter.dates.count
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
            return counter.dates.count - before
        }

        XCTAssertEqual(ticks(), 0, "never opened")
        for _ in 0..<2 {
            let opened = Date()
            transparency.setPopoverShown(true)
            XCTAssertGreaterThan(ticks(), 3, "open")
            XCTAssertGreaterThan(try XCTUnwrap(counter.dates.last), opened)
            transparency.setPopoverShown(false)
            XCTAssertEqual(ticks(), 0, "closed again")
        }
    }
}
