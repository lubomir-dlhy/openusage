import SwiftUI

// Small views that read fast-changing popover state on behalf of the dashboard. A value read in a
// large view's own body re-renders everything in it, every metric row included.

/// Handles the popover opening and closing.
struct PopoverShownModifier: ViewModifier {
    let transparency: PopoverTransparencyStore
    let onChange: (Bool) -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: transparency.popoverShown) { _, shown in onChange(shown) }
            .environment(\.popoverIsVisible, transparency.popoverShown)
            // Nobody can see a closed popover, but SwiftUI would still run its animations frame by frame.
            .transaction { Motion.applyReduction(to: &$0, enabled: !transparency.popoverShown) }
    }
}

/// Supplies the providers that are refreshing right now. A closed popover doesn't track them.
struct RefreshingScope<Content: View>: View {
    @Environment(WidgetDataStore.self) private var dataStore
    @Environment(\.popoverIsVisible) private var popoverIsVisible
    @ViewBuilder let content: (Set<String>) -> Content

    var body: some View {
        content(popoverIsVisible ? dataStore.refreshingProviderIDs : [])
    }
}

/// Re-renders time-dependent content every `interval` seconds and whenever the popover opens, so the
/// first frame never shows an old countdown.
struct PopoverClock<Content: View>: View {
    @Environment(\.popoverIsVisible) private var popoverIsVisible
    let interval: TimeInterval
    @ViewBuilder let content: (Date) -> Content

    var body: some View {
        let _ = popoverIsVisible
        TimelineView(.periodic(from: .now, by: interval)) { context in
            content(context.date)
        }
    }
}
