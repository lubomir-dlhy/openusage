import AppKit
import SwiftUI
import XCTest
@testable import OpenUsage

@MainActor
final class DashboardCardRenderTests: XCTestCase {
    @Observable
    final class Model {
        var expanded: Set<Int> = []
        var title = "a"
        var parentValue = 0
        @ObservationIgnored var renders: [Int] = []
        @ObservationIgnored var seen: [String] = []
        @ObservationIgnored var setOwnerState: ((Int) -> Void)?
        @ObservationIgnored var setBinding: ((Int) -> Void)?
    }

    /// Built like the dashboard: a list that hands itself to each card, under a parent that rebuilds it.
    private struct Parent: View {
        let model: Model
        @State private var bound = 0

        var body: some View {
            let _ = model.setBinding = { bound = $0 }
            List(plain: model.parentValue / 10, bound: $bound).environment(model)
        }
    }

    private struct List: View {
        @Environment(Model.self) var model
        @Environment(\.colorScheme) var colorScheme
        let plain: Int
        @Binding var bound: Int
        @State var owned = 0

        var body: some View {
            let _ = model.setOwnerState = { owned = $0 }
            VStack {
                ForEach(0..<3, id: \.self) { Card(list: self, id: $0, isExpanded: model.expanded.contains($0)) }
            }
        }

        func content(_ id: Int, isExpanded: Bool) -> some View {
            let _ = model.renders.append(id)
            let _ = model.seen.append("\(plain) \(bound) \(owned) \(colorScheme) \(model.title) \(isExpanded)")
            return Text(model.title)
        }
    }

    private struct Card: View {
        let list: List
        let id: Int
        let isExpanded: Bool
        var body: some View { list.content(id, isExpanded: isExpanded) }
    }

    func testACardRendersOnlyForItsOwnChangesAndForAnythingTheListHolds() {
        let model = Model()
        let host = NSHostingView(rootView: AnyView(Parent(model: model).environment(\.colorScheme, .light)))
        host.frame = CGRect(x: 0, y: 0, width: 200, height: 200)
        host.layoutSubtreeIfNeeded()

        func check(_ what: String, _ change: () -> Void, renders: [Int], seen: String?, line: UInt = #line) {
            model.renders = []
            model.seen = []
            change()
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(model.renders.sorted(), renders, what, line: line)
            XCTAssertEqual(Set(model.seen), seen.map { [$0] } ?? [], what, line: line)
        }

        // Mounting can still be settling, which renders every card once more.
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        host.layoutSubtreeIfNeeded()

        check("one card expands", { model.expanded = [1] }, renders: [1], seen: "0 0 0 light a true")
        check("one card collapses", { model.expanded = [] }, renders: [1], seen: "0 0 0 light a false")
        check("the parent rebuilds the same list", { model.parentValue = 1 }, renders: [], seen: nil)
        check("plain property", { model.parentValue = 10 }, renders: [0, 1, 2], seen: "1 0 0 light a false")
        check("list state", { model.setOwnerState?(5) }, renders: [0, 1, 2], seen: "1 0 5 light a false")
        check("binding", { model.setBinding?(7) }, renders: [0, 1, 2], seen: "1 7 5 light a false")
        check("observed data", { model.title = "b" }, renders: [0, 1, 2], seen: "1 7 5 light b false")
        check("environment", {
            host.rootView = AnyView(Parent(model: model).environment(\.colorScheme, .dark))
        }, renders: [0, 1, 2], seen: "1 7 5 dark b false")
    }
}
