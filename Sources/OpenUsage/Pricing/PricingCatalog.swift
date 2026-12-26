import Foundation

/// One pricing source (LiteLLM or models.dev) as a flat model-key -> rates table with ccusage's
/// lookup semantics: exact key first, then a boundary-aware fuzzy match that tolerates provider
/// prefixes (`xai/grok-4.3`), separator variants (`.` / `@` vs `-`), and date suffixes
/// (`claude-sonnet-4` -> `claude-sonnet-4-20250514`) without conflating numeric versions
/// (`claude-sonnet-4` never matches `claude-sonnet-4-5`).
struct PricingCatalog: Sendable, Equatable {
    var entries: [String: ModelRates]
    /// When the source published its data (informational, for logs).
    var retrievedAt: String?

    init(entries: [String: ModelRates] = [:], retrievedAt: String? = nil) {
        self.entries = entries
        self.retrievedAt = retrievedAt
    }

    func findExact(_ model: String) -> (key: String, rates: ModelRates)? {
        entries[model].map { (model, $0) }
    }

    /// Merge another catalog on top of this one; `other`'s entries win per key.
    func merging(_ other: PricingCatalog) -> PricingCatalog {
        var merged = entries
        merged.merge(other.entries) { _, new in new }
        return PricingCatalog(entries: merged, retrievedAt: other.retrievedAt ?? retrievedAt)
    }
}

extension PricingCatalog {
    /// Normalizes separator variants: `.` and `@` become `-` (`grok-4.3` -> `grok-4-3`).
    static func normalizedKey(_ value: String) -> String {
        guard value.contains(".") || value.contains("@") else { return value }
        return value.replacingOccurrences(of: ".", with: "-").replacingOccurrences(of: "@", with: "-")
    }
}
