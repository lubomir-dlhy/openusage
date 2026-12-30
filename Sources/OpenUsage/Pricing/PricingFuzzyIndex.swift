import Foundation

/// The fuzzy half of catalog lookup (port of ccusage pricing.rs): finds the catalog key a model name
/// contains, or is contained in, at word boundaries. Keys are normalized and ordered once per
/// catalog, so a lookup only compares bytes and stops at the first match.
struct PricingFuzzyIndex: Sendable {
    private struct Candidate {
        let key: String
        /// Ranges into `bytes`; the same range when normalizing changes nothing.
        let raw: Range<Int>
        let normalized: Range<Int>
    }

    /// Longest key first, then lexicographically smallest, so the first match is the best one.
    private let candidates: [Candidate]
    private let bytes: [UInt8]

    init(keys: some Collection<String>) {
        let measured: [(key: String, count: Int)] = keys.map { ($0, $0.count) }
        let ordered = measured.sorted { lhs, rhs in
            lhs.count == rhs.count ? lhs.key < rhs.key : lhs.count > rhs.count
        }
        var candidates: [Candidate] = []
        var bytes: [UInt8] = []
        candidates.reserveCapacity(ordered.count)
        for (key, _) in ordered {
            let raw = Self.append(key, to: &bytes)
            let normalizedKey = PricingCatalog.normalizedKey(key)
            let normalized = normalizedKey == key ? raw : Self.append(normalizedKey, to: &bytes)
            candidates.append(Candidate(key: key, raw: raw, normalized: normalized))
        }
        self.candidates = candidates
        self.bytes = bytes
    }

    private static func append(_ value: String, to bytes: inout [UInt8]) -> Range<Int> {
        let start = bytes.count
        bytes.append(contentsOf: value.utf8)
        return start..<bytes.count
    }

    /// The best key matching `model` on the raw or separator-normalized forms.
    func bestKey(for model: String) -> String? {
        let raw = Array(model.utf8)
        let normalized = Array(PricingCatalog.normalizedKey(model).utf8)
        let modelIsNormalized = raw == normalized
        return bytes.withUnsafeBufferPointer { bytes in
            raw.withUnsafeBufferPointer { raw in
                normalized.withUnsafeBufferPointer { normalized in
                    candidates.first { candidate in
                        if Self.matches(raw[...], bytes[candidate.raw]) { return true }
                        if modelIsNormalized, candidate.raw == candidate.normalized { return false }
                        return Self.matches(normalized[...], bytes[candidate.normalized])
                    }?.key
                }
            }
        }
    }

    private typealias Bytes = Slice<UnsafeBufferPointer<UInt8>>

    /// Either name may carry the extra prefix or suffix, so the shorter one is looked up in the longer.
    private static func matches(_ lhs: Bytes, _ rhs: Bytes) -> Bool {
        lhs.count >= rhs.count
            ? contains(UnsafeBufferPointer(rebasing: lhs), key: UnsafeBufferPointer(rebasing: rhs))
            : contains(UnsafeBufferPointer(rebasing: rhs), key: UnsafeBufferPointer(rebasing: lhs))
    }

    /// Finds `key` inside `value` only where the surrounding characters are non-alphanumeric
    /// boundaries, and the suffix does not continue a numeric version.
    private static func contains(_ value: UnsafeBufferPointer<UInt8>, key: UnsafeBufferPointer<UInt8>) -> Bool {
        guard let first = key.first else { return false }
        for start in 0...(value.count - key.count) where value[start] == first {
            guard start == 0 || !value[start - 1].isASCIIAlphanumeric else { continue }
            let end = start + key.count
            guard value[start..<end].elementsEqual(key) else { continue }
            if suffixAllowsMatch(key: key, suffix: value[end...]) { return true }
        }
        return false
    }

    private static func suffixAllowsMatch(key: UnsafeBufferPointer<UInt8>, suffix: Bytes) -> Bool {
        guard let separator = suffix.first else { return true }
        if separator.isASCIIAlphanumeric { return false }
        return !suffixStartsWithNumericModelVersion(key: key, suffix: suffix)
    }

    /// Rejects matches where the suffix looks like a version continuation of a numeric key
    /// (`claude-sonnet-4` + `-5-...`), while allowing 8-digit date suffixes (`-20250514`).
    private static func suffixStartsWithNumericModelVersion(key: UnsafeBufferPointer<UInt8>, suffix: Bytes) -> Bool {
        let dateSuffixDigits = 8
        guard let last = key.last, last.isASCIIDigit else { return false }
        guard let separator = suffix.first, separator == UInt8(ascii: "-") || separator == UInt8(ascii: ".") else {
            return false
        }
        let rest = suffix.dropFirst()
        let digitCount = rest.prefix(while: \.isASCIIDigit).count
        guard digitCount > 0 else { return false }
        let afterDigits = rest.dropFirst(digitCount).first
        let isDateSuffix = digitCount == dateSuffixDigits && (afterDigits.map { !$0.isASCIIAlphanumeric } ?? true)
        return !isDateSuffix
    }
}

private extension UInt8 {
    var isASCIIDigit: Bool { self >= UInt8(ascii: "0") && self <= UInt8(ascii: "9") }
    var isASCIIAlphanumeric: Bool {
        isASCIIDigit
            || (self >= UInt8(ascii: "a") && self <= UInt8(ascii: "z"))
            || (self >= UInt8(ascii: "A") && self <= UInt8(ascii: "Z"))
    }
}
