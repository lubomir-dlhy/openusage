import SwiftUI

/// Re-renders time-dependent content every `interval` seconds while the popover is open, and once when it
/// opens, so the first frame never shows an old countdown. A closed popover schedules nothing: hiding the
/// panel doesn't pause a `TimelineView`, which would otherwise wake the Mac all day.
struct PopoverClock<Content: View>: View {
    @Environment(\.popoverIsVisible) private var popoverIsVisible
    let interval: TimeInterval
    @ViewBuilder let content: (Date) -> Content

    var body: some View {
        TimelineView(PopoverClockSchedule(interval: interval, isRunning: popoverIsVisible)) { context in
            content(context.date)
        }
    }
}

private struct PopoverClockSchedule: TimelineSchedule {
    let interval: TimeInterval
    let isRunning: Bool

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> AnySequence<Date> {
        guard isRunning else { return AnySequence([startDate]) }
        return AnySequence(sequence(first: startDate) { $0.addingTimeInterval(interval) })
    }
}
