import SwiftUI

/// One account row's resolved content, built by `WidgetGroupedListView`.
struct AccountTableRow: Identifiable {
    let group: ProviderGroup
    let name: String
    /// Full name for the hover tooltip; the row name truncates in its fixed column.
    let fullName: String
    let plan: String?
    var renewal: SubscriptionRenewal?
    let entries: [AccountTable.Entry]
    let notice: String?
    let staleness: StalenessHint?
    let refreshing: Bool
    let isExpanded: Bool
    var id: String { group.provider.id }
}

/// Compact-density card for a provider with several accounts: shared limit columns, one row per
/// account, the account's full card unfolding under its row on click.
struct AccountTableCard<Detail: View, Menu: View, RowGesture: Gesture>: View {
    let familyName: String
    let icon: IconSource
    let rows: [AccountTableRow]
    let reorderSpaceName: String
    let activeRowID: String?
    let onToggle: (String) -> Void
    let onToggleAll: () -> Void
    @ViewBuilder let detail: (AccountTableRow, Set<String>) -> Detail
    @ViewBuilder let menu: (ProviderGroup) -> Menu
    let rowGesture: (ProviderGroup) -> RowGesture

    private static var nameWidth: CGFloat { 156 }
    /// Balance columns (credits) matter less than the limits, so they take a narrow fixed column and
    /// the limit bars share the rest.
    private static var balanceWidth: CGFloat { 64 }

    var body: some View {
        let columns = AccountTable.columns(rows.map(\.entries))
        let limitColumns = Set(rows.flatMap(\.entries).filter(\.data.isBounded).map(\.data.title))
        let anyExpanded = rows.contains(where: \.isExpanded)
        VStack(alignment: .leading, spacing: 6) {
            header(expanded: anyExpanded)
            if !columns.isEmpty {
                columnHeader(columns, limitColumns: limitColumns)
            }
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { Divider().opacity(0.5) }
                accountRow(row, columns: columns, limitColumns: limitColumns)
                if row.isExpanded {
                    let shown = Set(columns.compactMap { AccountTable.cell(for: $0, in: row.entries)?.id })
                    detail(row, shown)
                        .padding(.horizontal, -4)
                        .padding(.top, 2)
                        .background(RoundedRectangle(cornerRadius: 8).fill(.quaternary.opacity(0.35)))
                        .padding(.bottom, 2)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .cardSurface()
    }

    private func header(expanded: Bool) -> some View {
        Button(action: onToggleAll) {
            HStack(spacing: 6) {
                ProviderIcon(source: icon, inset: 0.04)
                    .frame(width: 14, height: 14)
                Text(familyName)
                    .font(.system(size: 14, weight: .semibold))
                Text("\(rows.count) accounts")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                if let total = AccountTable.totalLast30Spend(rows.map(\.entries)) {
                    Text("·").foregroundStyle(.tertiary)
                    (Text(MetricFormatter.number(total, kind: .dollars, style: .tray))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        + Text(" / 30 days")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary))
                        .hoverTooltip(spendTooltip(total: total))
                }
                Spacer()
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(expanded ? "Collapse all \(familyName) accounts" : "Expand all \(familyName) accounts")
    }

    private func spendTooltip(total: Double) -> String {
        let accounts = rows.compactMap { row in
            AccountTable.last30Spend(in: row.entries).map {
                "\(row.name): " + MetricFormatter.number($0, kind: .dollars, style: .full)
            }
        }
        return (["Last 30 days, all accounts: " + MetricFormatter.number(total, kind: .dollars, style: .full)]
            + accounts + ["Estimated from local usage at API rates"]).joined(separator: "\n")
    }

    private func columnHeader(_ columns: [String], limitColumns: Set<String>) -> some View {
        HStack(spacing: 10) {
            Color.clear.frame(width: Self.nameWidth, height: 1)
            ForEach(columns, id: \.self) { title in
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .frame(width: limitColumns.contains(title) ? nil : Self.balanceWidth, alignment: .leading)
                    .frame(maxWidth: limitColumns.contains(title) ? .infinity : nil, alignment: .leading)
                    .hoverTooltip(title)
            }
        }
    }

    private func accountRow(_ row: AccountTableRow, columns: [String], limitColumns: Set<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                AccountTableNameColumn(row: row)
                    .frame(width: Self.nameWidth, alignment: .leading)
                ForEach(columns, id: \.self) { title in
                    AccountTableCell(entry: AccountTable.cell(for: title, in: row.entries), title: title)
                        .frame(width: limitColumns.contains(title) ? nil : Self.balanceWidth, alignment: .leading)
                        .frame(maxWidth: limitColumns.contains(title) ? .infinity : nil, alignment: .leading)
                }
                if columns.isEmpty { Spacer(minLength: 0) }
            }
            AccountTableChips(row: row)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture { onToggle(row.id) }
        .accessibilityAddTraits(.isButton)
        .opacity(activeRowID == row.id ? 0 : 1)
        .highPriorityGesture(rowGesture(row.group))
        .contextMenu { menu(row.group) }
        .reorderFrame(id: row.id, in: .named(reorderSpaceName))
    }
}

private struct AccountTableNameColumn: View {
    let row: AccountTableRow

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(row.name)
                    .font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .truncationMode(.middle)
                    .hoverTooltip(row.fullName)
                    .overlay(alignment: .leading) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(.tertiary)
                            .rotationEffect(.degrees(row.isExpanded ? 90 : 0))
                            .frame(width: 8)
                            .offset(x: -9)
                            .accessibilityHidden(true)
                    }
                if let notice = row.notice {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                        .hoverTooltip(notice)
                } else if let staleness = row.staleness, !row.refreshing {
                    Image(systemName: "clock")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .hoverTooltip(staleness.tooltip)
                }
                if row.refreshing {
                    ProgressView().controlSize(.mini)
                }
            }
            if let subline {
                subline
                    .font(.system(size: 11.5))
                    .lineLimit(1)
                    .hoverTooltip(sublineTooltip)
            }
        }
    }

    private var spend: Double? { AccountTable.last30Spend(in: row.entries) }

    /// "Max 20x · $7.4K/30d", with the amount carrying the weight and the period kept quiet.
    private var subline: Text? {
        let amount = spend.map {
            Text(MetricFormatter.number($0, kind: .dollars, style: .tray)).fontWeight(.medium).foregroundStyle(.secondary)
                + Text("/30d").foregroundStyle(.tertiary)
        }
        let plan = row.plan.map { Text($0).foregroundStyle(.secondary) }
        switch (plan, amount) {
        case let (plan?, amount?): return plan + Text(" · ").foregroundStyle(.tertiary) + amount
        case let (plan?, nil): return plan
        case let (nil, amount?): return amount
        case (nil, nil): return nil
        }
    }

    private var sublineTooltip: String? {
        let parts = [
            row.plan.map { "Plan: \($0)" },
            spend.map { "Last 30 days: " + MetricFormatter.number($0, kind: .dollars, style: .full) }
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: "\n")
    }
}

/// The renewal and reset tags, on one line under the whole row so they never stack.
private struct AccountTableChips: View {
    let row: AccountTableRow

    var body: some View {
        let resets = AccountTable.resets(in: row.entries)
        if row.renewal != nil || resets != nil {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                HStack(spacing: 5) {
                    if let renewal = row.renewal {
                        AccountRenewalChip(renewal: renewal, now: context.date)
                    }
                    if let resets {
                        AccountResetsChip(resets: resets, now: context.date)
                    }
                }
            }
        }
    }
}

/// A small capsule tag under an account's name; the details live in its tooltip.
private struct AccountChip: View {
    let icon: String
    let text: String
    var detail: String? = nil
    var iconStyle: AnyShapeStyle = AnyShapeStyle(.secondary)
    let tooltip: String

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(iconStyle)
            Text(text)
                .foregroundStyle(.secondary)
            if let detail {
                Text("· " + detail)
                    .foregroundStyle(.tertiary)
            }
        }
        .font(.system(size: 11, weight: .medium))
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Capsule().fill(.quaternary.opacity(0.6)))
        .hoverTooltip(tooltip)
    }
}

private func countdown(_ remaining: TimeInterval) -> String {
    Formatters.expiryCountdown(remaining) ?? Formatters.imminent
}

/// "💳 25 Oct": the subscription's next billing event — a renewal, a cancellation ending access
/// ("Ends 14 Nov"), or a scheduled plan change ("↓ Plus 14 Nov").
private struct AccountRenewalChip: View {
    let renewal: SubscriptionRenewal
    let now: Date

    var body: some View {
        AccountChip(
            icon: icon,
            text: text,
            detail: daysLeft,
            iconStyle: renewal.status == .ends ? Theme.notice : AnyShapeStyle(.secondary),
            tooltip: tooltip
        )
    }

    private var icon: String {
        switch renewal.status {
        case .renews, .billingDay: "creditcard"
        case .ends: "xmark.circle"
        case .upgrades: "arrow.up.circle"
        case .downgrades: "arrow.down.circle"
        case .changes: "arrow.left.arrow.right.circle"
        }
    }

    private var text: String {
        let date = renewal.date.formatted(.dateTime.month(.abbreviated).day())
        switch renewal.status {
        case .renews, .billingDay: return date
        case .ends: return "Ends " + date
        case .upgrades, .downgrades, .changes: return [renewal.newPlan, date].compactMap { $0 }.joined(separator: " ")
        }
    }

    /// Whole calendar days until the date: "27d", or "today".
    private var daysLeft: String? {
        let calendar = Calendar.current
        guard let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: renewal.date)
        ).day, days >= 0 else { return nil }
        return days == 0 ? "today" : "\(days)d"
    }

    private var tooltip: String {
        let date = renewal.date.formatted(date: .long, time: .omitted)
        let plan = renewal.newPlan ?? "another plan"
        let headline = switch renewal.status {
        case .renews: "Subscription renews " + date
        case .billingDay: "Subscription bills " + date
        case .ends: "Cancelled: access ends " + date
        case .upgrades: "Upgrades to \(plan) on " + date
        case .downgrades: "Downgrades to \(plan) on " + date
        case .changes: "Changes to \(plan) on " + date
        }
        var lines = [headline, "In " + countdown(renewal.date.timeIntervalSince(now))]
        if renewal.status == .billingDay { lines.append("From the billing day set in Customize") }
        return lines.joined(separator: "\n")
    }
}

/// "↻ 2 · 29 Oct": how many limit resets and when the first expires; the icon takes the soonest's
/// severity color. The tooltip lists every reset.
private struct AccountResetsChip: View {
    let resets: AccountTable.Resets
    let now: Date

    var body: some View {
        let soonest = resets.soonest
        let text = soonest.map { "\(resets.count) · " + $0.formatted(.dateTime.month(.abbreviated).day()) }
            ?? "\(resets.count)"
        AccountChip(
            icon: "arrow.counterclockwise",
            text: text,
            iconStyle: soonest.map { Theme.meterFill(WidgetData.expirySeverity(secondsRemaining: $0.timeIntervalSince(now))) }
                ?? AnyShapeStyle(.secondary),
            tooltip: tooltip
        )
    }

    private var tooltip: String {
        let heading = resets.count == 1 ? "1 limit reset available" : "\(resets.count) limit resets available"
        let dates = resets.expiries.enumerated().map { index, date in
            "\(index + 1). Expires \(date.formatted(date: .abbreviated, time: .shortened)) (in \(countdown(date.timeIntervalSince(now))))"
        }
        return ([heading] + dates).joined(separator: "\n")
    }
}

private struct AccountTableCell: View {
    let entry: AccountTable.Entry?
    let title: String

    var body: some View {
        if let data = entry?.data {
            if data.isBounded {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    meter(data, now: context.date)
                }
            } else {
                values(data)
            }
        } else {
            Text("–")
                .font(.system(size: 13.5))
                .foregroundStyle(.tertiary)
                .hoverTooltip("No \(title) limit for this account")
        }
    }

    private func meter(_ data: WidgetData, now: Date) -> some View {
        let state = data.meterState(now: now)
        let reset = data.compactTrailingText(now: now)
        // Narrow columns drop the reset's minutes ("1d 23h" → "1d"), then the reset; never an ellipsis.
        let shortReset = reset?.split(separator: " ").first.map(String.init).flatMap { $0.first?.isNumber == true ? $0 : nil }
        let resets = [reset, shortReset].compactMap { $0 }
        return VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                ForEach(Array(Set(resets)).sorted { $0.count > $1.count }, id: \.self) { text in
                    meterLine(data, state: state, reset: text)
                }
                meterLine(data, state: state, reset: nil)
            }
            AccountTableBar(fraction: data.fraction, severity: state.severity)
        }
        .hoverTooltip(meterTooltip(data, state: state, now: now))
    }

    private func meterLine(_ data: WidgetData, state: WidgetData.MeterState, reset: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            if case .spent = state { flame(state) }
            if case .runningOut = state { flame(state) }
            Text(MetricFormatter.number(data.displayedValue, kind: data.kind, style: .row))
                .font(.system(size: 14, weight: .semibold))
                .monospacedDigit()
            Spacer(minLength: 4)
            if let reset {
                Text(reset)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func flame(_ state: WidgetData.MeterState) -> some View {
        Image(systemName: "flame.fill")
            .font(.system(size: 10))
            .foregroundStyle(state.severity.map(Theme.meterFill) ?? AnyShapeStyle(Color.secondary))
    }

    private func meterTooltip(_ data: WidgetData, state: WidgetData.MeterState, now: Date) -> String {
        [ "\(title): \(data.headline)", data.resetTooltip(now: now), state.tooltip ]
            .compactMap { $0 }
            .joined(separator: "\n")
    }

    /// "used · off" → "off": the cell keeps one word; the tooltip carries the full reading.
    private func lastWord(_ label: String) -> String {
        label.components(separatedBy: "·").last?.trimmingCharacters(in: .whitespaces) ?? label
    }

    /// Compact amounts ("$2.5K", "62.5K credits") so the balance column stays narrow; the tooltip
    /// keeps the exact reading.
    private func values(_ data: WidgetData) -> some View {
        let selected = data.selectedValues
        let numbers = selected.map { MetricFormatter.number($0.number, kind: $0.kind, style: .tray) }
        // A lone labelled value ("$0.00 used · off") keeps one word under the amount.
        let caption: [String] = selected.count == 1
            ? [selected[0].label.map(lastWord)].compactMap { $0 }
            : zip(selected.dropFirst(), numbers.dropFirst()).map { value, number in
                value.label.map { "\(number) \($0)" } ?? number
            }
        let shortCaption = selected.count == 1 ? caption : Array(numbers.dropFirst())
        return VStack(alignment: .leading, spacing: 1) {
            Text(numbers.first ?? data.headline)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            if !caption.isEmpty {
                ViewThatFits(in: .horizontal) {
                    captionText(caption)
                    captionText(shortCaption)
                }
            }
        }
        .hoverTooltip("\(title): " + data.selectedValues.map { MetricFormatter.string(for: $0, style: .full) }
            .joined(separator: " · "))
    }

    private func captionText(_ parts: [String]) -> some View {
        Text(parts.joined(separator: " · "))
            .font(.system(size: 11))
            .foregroundStyle(.tertiary)
            .lineLimit(1)
            .fixedSize()
    }
}

private struct AccountTableBar: View {
    let fraction: Double
    let severity: WidgetData.MeterSeverity?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule()
                    .fill(severity.map(Theme.meterFill) ?? AnyShapeStyle(Color.secondary))
                    .frame(width: fraction > 0 ? max(4, proxy.size.width * min(fraction, 1)) : 0)
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}
