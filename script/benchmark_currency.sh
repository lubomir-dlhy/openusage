#!/bin/bash
# Run from the repo root. Pass a revision to benchmark its Formatters.swift.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
support=Sources/OpenUsage/Support
if [[ $# -gt 0 ]]; then
    git show "$1:$support/Formatters.swift" > "$tmp/source"
else
    cp "$support/Formatters.swift" "$tmp/source"
fi

# Compile just the production methods needed here, without the app or package dependencies.
{
    sed '/^    static func monthDayLabel/,$d' "$tmp/source"
    echo '}'
    sed '/^    static func string(for/,$d' "$support/MetricFormatter.swift"
    echo '}'
    echo 'enum ProviderParse {'
    sed -n '/^    static func clampPercent(/,/^    }/p' "$support/ProviderParse.swift"
    echo '}'
    cat <<'SWIFT'
typealias Row = (name: String, spend: Double?)

// AccountTableCard.spendTooltip with already aggregated synthetic spend.
func spendTooltip(rows: [Row], total: Double) -> String {
    let accounts = rows.compactMap { row in
        row.spend.map {
            "\(row.name): " + MetricFormatter.number($0, kind: .dollars, style: .full)
        }
    }
    return (["Last 30 days, all accounts: " + MetricFormatter.number(total, kind: .dollars, style: .full)]
        + accounts + ["Estimated from local usage at API rates"]).joined(separator: "\n")
}

for count in [2, 10, 50, 500] {
    let rows: [Row] = (1...count).map { ("team-\($0)", Double($0) * 3.11) }
    let total = rows.reduce(0) { $0 + ($1.spend ?? 0) }
    let expected = spendTooltip(rows: rows, total: total)
    var samples = [UInt64]()
    for _ in 0..<21 {
        let start = DispatchTime.now().uptimeNanoseconds
        let result = spendTooltip(rows: rows, total: total)
        samples.append(DispatchTime.now().uptimeNanoseconds - start)
        precondition(result.utf8.elementsEqual(expected.utf8))
    }
    print("\(count) accounts: \(Double(samples.sorted()[10]) / 1e6) ms median")
}
SWIFT
} > "$tmp/main.swift"
swiftc -swift-version 6 -O "$tmp/main.swift" Sources/OpenUsage/Models/MetricKind.swift -o "$tmp/benchmark"
"$tmp/benchmark"
