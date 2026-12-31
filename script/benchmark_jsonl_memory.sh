#!/bin/bash
# Run from the repository root on macOS. Each scan gets a fresh process.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
src=Sources/OpenUsage
scanner=$src/Providers/Claude/ClaudeLogUsageScanner.swift
{
    echo 'import Foundation'
    sed -n '/^struct TokenBreakdown:/,/^}/p' "$src/Pricing/ModelRates.swift"
    echo 'enum Parse {'
    sed -n '/^    struct Entry:/,/^    }$/p; /^    static func parseFile(/,/MARK: - Deduplication/p' "$scanner"
    echo '}'
    sed -n '/^private extension UInt8 {/,/^}/p' "$scanner"
} > "$tmp/Parse.swift"
cat > "$tmp/main.swift" <<'SWIFT'
import Foundation

let path = CommandLine.arguments[1]
let count = Int(CommandLine.arguments[2])!
let stride = Int(CommandLine.arguments[3])!
try autoreleasepool {
    let result = try JSONLStreamingReader.read(path: path, initialState: 0) { data, batches in
        batches += 1
        return Parse.parseFile(data)
    }
    let entries = result.items!
    precondition(entries.count == count / stride && result.parsedOffset == count * 2048)
    precondition(result.endsAtLineBoundary && result.oversizedRecordCount == 0)
    for (i, entry) in entries.enumerated() {
        precondition(entry.messageID == "msg-\(i * stride)" && entry.model == "claude-test")
        precondition(entry.tokens.input == 12 && entry.tokens.output == 3)
    }
    print("records=\(count) stride=\(stride) entries=\(entries.count) batches=\(result.state) offset=\(result.parsedOffset)")
}
SWIFT
swiftc -O -swift-version 6 "$src/Providers/JSONLStreamingReader.swift" \
    "$src/Support/OpenUsageISO8601.swift" "$tmp/Parse.swift" "$tmp/main.swift" -o "$tmp/read"
for spec in '32 32' '32768 32' '32768 1'; do
    read -r count stride <<< "$spec"
    python3 - "$tmp/input" "$count" "$stride" <<'PY'
import sys
with open(sys.argv[1], 'wb') as f:
    for i in range(int(sys.argv[2])):
        line = ('{"timestamp":"2026-01-01T00:00:00Z","message":{"id":"msg-%d","model":"claude-test",'
                '"usage":{"input_tokens":12,"output_tokens":3}},"text":"' % i
                if i % int(sys.argv[3]) == 0 else '{"type":"tool","text":"')
        f.write(line.encode().ljust(2045, b'x') + b'"}\n')
PY
    /usr/bin/time -l "$tmp/read" "$tmp/input" "$count" "$stride" 2>&1 |
        grep -E 'records=|real |maximum resident|peak memory'
done
