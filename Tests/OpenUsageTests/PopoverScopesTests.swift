import Observation
import SwiftUI
import XCTest
@testable import OpenUsage

@MainActor
final class PopoverScopesTests: XCTestCase {
    func testOpeningDoesNotReRenderTheContentAndClosedChangesDoNotAnimate() {
        let transparency = PopoverTransparencyStore(defaults: makeDefaults("Shown"))
        let probe = Probe()
        var signals: [Bool] = []
        let host = makeHost(AnimatedView(probe: probe)
            .modifier(PopoverShownModifier(transparency: transparency) { signals.append($0) }))

        probe.value = 1
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(probe.animatedChanges, [false], "closed: the new value must simply be there")
        let renders = probe.renders

        transparency.setPopoverShown(true)
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(signals, [true])
        XCTAssertEqual(probe.renders, renders, "opening alone must not re-render the content")

        probe.value = 2
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(probe.animatedChanges, [false, true], "open: changes still animate")

        transparency.setPopoverShown(false)
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(signals, [true, false])
    }

    func testRefreshingChangesReRenderOnlyTheScopeAndOnlyWhileOpen() {
        let transparency = PopoverTransparencyStore(defaults: makeDefaults("Refreshing"))
        let store = WidgetDataStore(registry: .mock, providers: [], defaults: makeDefaults("RefreshingStore"))
        let probe = Probe()
        var scopes: [Set<String>] = []
        let host = makeHost(RefreshingList(probe: probe) { scopes.append($0) }
            .modifier(PopoverShownModifier(transparency: transparency) { _ in })
            .environment(store))
        let renders = probe.renders
        XCTAssertEqual(scopes, [[]])

        store.refreshingProviderIDs = ["claude"]
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(scopes, [[]], "closed: nobody can see the spinner")

        transparency.setPopoverShown(true)
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(scopes.last, ["claude"], "opening mid-refresh must show it at once")

        store.refreshingProviderIDs = []
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(scopes.last, [])
        XCTAssertEqual(probe.renders, renders, "the surrounding list must not re-render")
    }

    /// The account table's expanded rows are view state that only the scope's content reads.
    func testOwnerStateReadInsideTheScopeStillUpdatesIt() {
        let store = WidgetDataStore(registry: .mock, providers: [], defaults: makeDefaults("ScopeState"))
        let probe = Probe()
        var expanded: [Bool] = []
        let host = makeHost(ExpandableList(probe: probe) { expanded.append($0) }.environment(store))

        probe.toggle?()
        host.layoutSubtreeIfNeeded()

        XCTAssertEqual(expanded.first, false)
        XCTAssertEqual(expanded.last, true)
    }

    func testClockContentIsCurrentAsSoonAsThePopoverOpens() throws {
        let transparency = PopoverTransparencyStore(defaults: makeDefaults("Clock"))
        var dates: [Date] = []
        let host = makeHost(PopoverClock(interval: 3600) { date in
            let _ = dates.append(date)
            Color.clear
        }.modifier(PopoverShownModifier(transparency: transparency) { _ in }))
        let renders = dates.count
        Thread.sleep(forTimeInterval: 0.05)

        let opened = Date()
        transparency.setPopoverShown(true)
        host.layoutSubtreeIfNeeded()

        XCTAssertGreaterThan(dates.count, renders)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(dates.last), opened)
    }

    func testPanelHeightChangeResizesThePanelWithoutReRenderingItsOwner() async {
        let previous = MenuBarPopover.applyHeight
        defer { MenuBarPopover.applyHeight = previous }
        let resized = expectation(description: "panel height applied")
        MenuBarPopover.applyHeight = { if $0 == 432 { resized.fulfill() } }
        let probe = Probe()
        let host = makeHost(HeightOwner(probe: probe))
        // SwiftUI evaluates geometry effects only for content drawn in a window.
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        window.contentView = host
        window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
        window.orderFrontRegardless()
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        let renders = probe.renders

        probe.setHeight?(432)
        host.layoutSubtreeIfNeeded()
        window.displayIfNeeded()

        await fulfillment(of: [resized], timeout: 2)
        XCTAssertEqual(probe.renders, renders)
    }

    func testARestingDashboardDoesNotReadTheShownSignal() {
        var reads = 0
        func shown() -> Bool { reads += 1; return true }
        XCTAssertFalse(DashboardView.screenTransitionIsActive(
            reduceAnimations: false, panelShown: shown(), screenSlideID: 2, animatedSlideID: 2, slideProgress: 1
        ))
        XCTAssertEqual(reads, 0)
    }

    private func makeHost(_ view: some View) -> NSView {
        let host = NSHostingView(rootView: view)
        host.frame = NSRect(x: 0, y: 0, width: 200, height: 300)
        host.layoutSubtreeIfNeeded()
        return host
    }

    private func makeDefaults(_ name: String) -> UserDefaults {
        let suite = "PopoverScopesTests.\(name)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return defaults
    }
}

@MainActor
@Observable
private final class Probe {
    var value = 0
    @ObservationIgnored var renders = 0
    @ObservationIgnored var animatedChanges: [Bool] = []
    @ObservationIgnored var setHeight: ((CGFloat) -> Void)?
    @ObservationIgnored var toggle: (() -> Void)?
}

private struct AnimatedView: View {
    let probe: Probe

    var body: some View {
        let value = probe.value
        let _ = probe.renders += 1
        Color.clear
            .frame(width: CGFloat(10 + value))
            .transaction(value: value) { probe.animatedChanges.append($0.animation != nil) }
            .animation(.linear(duration: 1), value: value)
    }
}

private struct RefreshingList: View {
    let probe: Probe
    let onScope: (Set<String>) -> Void

    var body: some View {
        let _ = probe.renders += 1
        RefreshingScope { ids in
            let _ = onScope(ids)
            Text(ids.joined())
        }
    }
}

private struct ExpandableList: View {
    let probe: Probe
    let onScope: (Bool) -> Void
    @State private var isExpanded = false

    var body: some View {
        let _ = probe.toggle = { isExpanded.toggle() }
        RefreshingScope { _ in
            let _ = onScope(isExpanded)
            Text("row")
        }
    }
}

private struct HeightOwner: View {
    let probe: Probe
    @State private var height: CGFloat = 300

    var body: some View {
        let _ = probe.renders += 1
        let _ = probe.setHeight = { height = $0 }
        Text("content").drivesPanelHeight($height)
    }
}
