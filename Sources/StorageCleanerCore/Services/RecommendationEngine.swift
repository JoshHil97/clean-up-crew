import Foundation

/// A single prioritised suggestion shown on the dashboard.
public struct Recommendation: Identifiable, Sendable {
    public enum Impact: Int, Sendable, Comparable {
        case low = 0, medium, high
        public static func < (l: Impact, r: Impact) -> Bool { l.rawValue < r.rawValue }
    }

    public let id = UUID()
    public let title: String
    public let detail: String
    public let estimatedSavings: ByteCount
    public let impact: Impact
    /// The concrete files this recommendation would act on, so acting on it can
    /// pre-populate a cleaning plan.
    public let targets: [FileNode]

    public init(title: String, detail: String, estimatedSavings: ByteCount, impact: Impact, targets: [FileNode]) {
        self.title = title
        self.detail = detail
        self.estimatedSavings = estimatedSavings
        self.impact = impact
        self.targets = targets
    }
}

/// Turns a scan into a ranked list of "biggest wins" suggestions.
///
/// The engine is a collection of independent *rules*, each producing at most one
/// recommendation. Results are ranked by estimated savings so the largest wins
/// float to the top — matching the prompt's "prioritise highest storage
/// savings" requirement. Rules never recommend anything the `SafetyEvaluator`
/// would block.
public struct RecommendationEngine: RecommendationProducing {

    private let safety: SafetyEvaluating

    public init(safety: SafetyEvaluating = SafetyEvaluator()) {
        self.safety = safety
    }

    public func recommendations(from result: ScanResult) -> [Recommendation] {
        let all = result.root.flattened()
        var recs: [Recommendation] = []

        if let r = developerArtifactRule(all) { recs.append(r) }
        if let r = cacheRule(all)             { recs.append(r) }
        if let r = oldDownloadsRule(all)      { recs.append(r) }
        if let r = largeVideosRule(all)       { recs.append(r) }
        if let r = trashRule(all)             { recs.append(r) }

        return recs
            .filter { $0.estimatedSavings.bytes > 0 }
            // Rank by impact tier, then by raw savings within a tier. Both
            // `Impact` and `ByteCount` are `Comparable`, so the standard-library
            // tuple comparison gives us the lexicographic ordering for free.
            .sorted { ($0.impact, $0.estimatedSavings) > ($1.impact, $1.estimatedSavings) }
    }

    // MARK: Rules

    private func safeTargets(_ nodes: [FileNode]) -> [FileNode] {
        nodes.filter { safety.evaluate($0.url).isDeletable }
    }

    private func developerArtifactRule(_ nodes: [FileNode]) -> Recommendation? {
        let targets = safeTargets(nodes.filter {
            $0.category == .developerArtifacts ||
            LocationCatalog.developerArtifactDirectories.contains($0.name)
        })
        let total = targets.reduce(ByteCount.zero) { $0 + $1.size }
        guard total.bytes > 0 else { return nil }
        return Recommendation(
            title: "Reclaim \(total.formatted) of developer build artifacts",
            detail: "Regenerable folders like node_modules, DerivedData and build output that your tools rebuild automatically.",
            estimatedSavings: total, impact: .high, targets: targets
        )
    }

    private func cacheRule(_ nodes: [FileNode]) -> Recommendation? {
        let targets = safeTargets(nodes.filter { $0.category == .caches })
        let total = targets.reduce(ByteCount.zero) { $0 + $1.size }
        guard total.bytes > 0 else { return nil }
        return Recommendation(
            title: "Clear \(total.formatted) of caches",
            detail: "Application and browser caches. Apps rebuild these on next launch.",
            estimatedSavings: total, impact: .medium, targets: targets
        )
    }

    private func oldDownloadsRule(_ nodes: [FileNode]) -> Recommendation? {
        let downloads = nodes.filter {
            $0.category == .downloads || $0.url.path.lowercased().contains("/downloads/")
        }
        let old = safeTargets(downloads.filter { ($0.daysSinceLastUse() ?? 0) > 365 && !$0.isDirectory })
        let total = old.reduce(ByteCount.zero) { $0 + $1.size }
        guard total.bytes > 0 else { return nil }
        return Recommendation(
            title: "Review \(total.formatted) of downloads older than a year",
            detail: "Installers, archives and files in Downloads you haven't opened in over 12 months.",
            estimatedSavings: total, impact: .medium, targets: old
        )
    }

    private func largeVideosRule(_ nodes: [FileNode]) -> Recommendation? {
        let big = safeTargets(nodes.filter {
            $0.category == .videos && $0.size >= .gigabytes(1)
        })
        let total = big.reduce(ByteCount.zero) { $0 + $1.size }
        guard total.bytes > 0 else { return nil }
        return Recommendation(
            title: "Review \(total.formatted) of large videos",
            detail: "Individual video files over 1 GB. Consider archiving to an external drive.",
            estimatedSavings: total, impact: .low, targets: big
        )
    }

    private func trashRule(_ nodes: [FileNode]) -> Recommendation? {
        let trash = safeTargets(nodes.filter { $0.url.path.contains("/.Trash") })
        let total = trash.reduce(ByteCount.zero) { $0 + $1.size }
        guard total.bytes > 0 else { return nil }
        return Recommendation(
            title: "Empty \(total.formatted) from the Trash",
            detail: "Items already in the Trash still occupy disk space until emptied.",
            estimatedSavings: total, impact: .high, targets: trash
        )
    }
}
