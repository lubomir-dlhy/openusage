import AppKit
import SwiftUI
import XCTest
@testable import OpenUsage

@MainActor
final class ReorderStateTests: XCTestCase {
    private final class Counter { var renders = 0 }

    /// Stands in for the dashboard list: it hands the state to gestures but must not follow it.
    private struct List: View {
        let reorder: ReorderState
        let counter: Counter

        var body: some View {
            counter.renders += 1
            return Color.clear.overlay(alignment: .topLeading) { ReorderLiftOverlay(state: reorder) }
        }
    }

    private func makeLift(_ id: String, at location: CGPoint) -> ReorderLift {
        ReorderLift(
            id: id, payload: .customizeMetric(title: "Session"),
            sourceFrame: CGRect(x: 0, y: 0, width: 120, height: 30), touchOffset: .zero, location: location
        )
    }

    func testPointerMovesOnlyMoveTheLiftedCard() throws {
        let reorder = ReorderState(), counter = Counter()
        let host = NSHostingView(rootView: List(reorder: reorder, counter: counter))
        host.frame = CGRect(x: 0, y: 0, width: 200, height: 300)
        reorder.lift = makeLift("a", at: .zero)
        host.layoutSubtreeIfNeeded()
        let initial = counter.renders
        let top = try snapshot(host)

        for y in stride(from: 10, through: 200, by: 10) {
            reorder.lift?.location = CGPoint(x: 0, y: y)
            RunLoop.main.run(until: Date().addingTimeInterval(0.002))
            host.layoutSubtreeIfNeeded()
        }

        XCTAssertEqual(counter.renders, initial)
        XCTAssertNotEqual(try snapshot(host), top, "the card follows the pointer")
        reorder.lift = nil
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        host.layoutSubtreeIfNeeded()
        XCTAssertNotEqual(try snapshot(host), top, "dropping removes the card")
    }

    func testPreviewIsReusedOnlyForTheSameCard() {
        let start = ReorderLiftPreview(lift: makeLift("a", at: .zero))
        XCTAssertEqual(start, ReorderLiftPreview(lift: makeLift("a", at: CGPoint(x: 5, y: 90))))
        XCTAssertNotEqual(start, ReorderLiftPreview(lift: makeLift("b", at: .zero)))
    }

    private func snapshot(_ view: NSView) throws -> Data {
        let image = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: image)
        return try XCTUnwrap(image.tiffRepresentation)
    }
}
