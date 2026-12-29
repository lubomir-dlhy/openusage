import AppKit
import XCTest
@testable import OpenUsage

final class PanelGeometryTests: XCTestCase {
    func testHorizontalPlacementStaysInsideVisibleFrame() {
        let visible = NSRect(x: 0, y: 0, width: 500, height: 900)
        let left = PanelGeometry.clampedTopLeft(
            below: NSRect(x: -40, y: 850, width: 20, height: 20),
            width: 320,
            visibleFrame: visible
        )
        let right = PanelGeometry.clampedTopLeft(
            below: NSRect(x: 490, y: 850, width: 20, height: 20),
            width: 320,
            visibleFrame: visible
        )

        XCTAssertEqual(left.x, 8)
        XCTAssertEqual(right.x, 172)
        XCTAssertEqual(left.y, 846)
    }

    func testMaximumHeightUsesAvailableRoomAndDisplayCap() {
        let visible = NSRect(x: 0, y: 0, width: 1200, height: 1000)

        XCTAssertEqual(
            PanelGeometry.maximumHeight(topLeft: NSPoint(x: 100, y: 900), visibleFrame: visible),
            850
        )
    }

    func testOnlyAButtonFullyInsideAScreenCountsAsVisible() {
        let main = NSRect(x: 0, y: 0, width: 2304, height: 1296)
        let below = NSRect(x: 0, y: -982, width: 1512, height: 982)
        let parked = NSRect(x: 0, y: -11, width: 20, height: 22)

        XCTAssertTrue(PanelGeometry.isHidden(parked, screens: [main]))
        XCTAssertTrue(PanelGeometry.isHidden(parked, screens: [main, below]), "it overlaps the lower display's menu bar")
        XCTAssertFalse(PanelGeometry.isHidden(NSRect(x: 1589, y: 1269.5, width: 20, height: 22), screens: [main, below]))
        XCTAssertFalse(PanelGeometry.isHidden(NSRect(x: 900, y: -26.5, width: 20, height: 22), screens: [main, below]))
    }

    func testAPanelForAHiddenButtonOpensOnThePointersDisplay() {
        let main = NSRect(x: 0, y: 0, width: 2304, height: 1296)
        let second = NSRect(x: 2304, y: 200, width: 1512, height: 982)
        let menuBar = NSRect(x: 2304, y: 200, width: 1512, height: 949)

        // Without a menu bar on screen the visible frame reaches the top, which must not empty the anchor.
        for visible in [menuBar, second] {
            for pointer in [NSPoint(x: 3000, y: 600), NSPoint(x: second.maxX, y: second.maxY)] {
                let anchor = PanelGeometry.fallbackAnchor(pointer: pointer, screen: second, visibleFrame: visible)
                XCTAssertFalse(anchor.isEmpty)
                XCTAssertTrue(second.contains(anchor))
                XCTAssertFalse(anchor.intersects(main))

                let topLeft = PanelGeometry.clampedTopLeft(below: anchor, width: 340, visibleFrame: visible)
                XCTAssertEqual(topLeft.x, min(pointer.x, second.maxX - 340 - PanelGeometry.screenMargin))
                XCTAssertEqual(PanelGeometry.maximumHeight(topLeft: topLeft, visibleFrame: visible), floor(visible.height * 0.85))
            }
        }
    }

    func testShortDisplayMayShrinkBelowNormalMinimum() {
        let visible = NSRect(x: 0, y: 0, width: 500, height: 200)
        let maximum = PanelGeometry.maximumHeight(
            topLeft: NSPoint(x: 100, y: 190),
            visibleFrame: visible
        )

        XCTAssertEqual(maximum, 170)
        XCTAssertEqual(PanelGeometry.clampedHeight(600, maximum: maximum), 170)
    }

    func testHeightClampsToNormalMinimumAndDisplayMaximum() {
        XCTAssertEqual(PanelGeometry.clampedHeight(50, maximum: 700), 200)
        XCTAssertEqual(PanelGeometry.clampedHeight(900, maximum: 700), 700)
        XCTAssertEqual(PanelGeometry.clampedHeight(520, maximum: 700), 520)
    }

    func testChangingHeightKeepsTopEdgeFixed() {
        let topLeft = NSPoint(x: 120, y: 800)
        let short = PanelGeometry.frame(topLeft: topLeft, width: 320, height: 300)
        let tall = PanelGeometry.frame(topLeft: topLeft, width: 320, height: 650)

        XCTAssertEqual(short.maxY, topLeft.y)
        XCTAssertEqual(tall.maxY, topLeft.y)
        XCTAssertEqual(short.minX, tall.minX)
        XCTAssertEqual(short.width, tall.width)
    }

    func testFractionalAnchorAndHeightsKeepTopEdgeOnOneWholePoint() {
        // A status item on a half point puts the anchor at x.5; the morph passes fractional heights.
        let topLeft = NSPoint(x: 995, y: 949.5)

        let frames = (0...1610).map { step in
            PanelGeometry.frame(topLeft: topLeft, width: 320, height: 567 + CGFloat(step) / 10)
        }

        XCTAssertEqual(Set(frames.map(\.maxY)), [949])
        XCTAssertTrue(frames.allSatisfy { $0.minY == $0.minY.rounded() && $0.height == $0.height.rounded() })
    }
}
