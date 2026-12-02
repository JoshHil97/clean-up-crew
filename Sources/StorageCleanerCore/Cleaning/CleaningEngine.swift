import Foundation

/// Executes a `CleaningPlan`, enforcing safety on every single item.
///
/// ## Safety is enforced *here*, not just in the UI
/// The UI is expected to gate items, but this engine re-checks every item
/// against `SafetyEvaluator` immediately before touching it — a defence-in-depth
/// belt-and-braces guarantee that a protected path can never be removed even if
/// a bug in the UI let one through. A blocked item is reported, not deleted.
///
/// ## Reversibility first
/// `moveToTrash` is preferred and reversible via `NSFileManager.trashItem`,
/// which records the original location so the OS "Put Back" and our own Undo
/// both work. Permanent deletion is only ever performed when the plan item
/// explicitly requests it (which the UI only allows after a second
/// confirmation).
public actor CleaningEngine: CleaningExecuting {

    private let fileManager: FileManager
    private let safety: SafetyEvaluating

    public init(
        fileManager: FileManager = .default,
        safety: SafetyEvaluating = SafetyEvaluator()
    ) {
        self.fileManager = fileManager
        self.safety = safety
    }

    public func perform(_ plan: CleaningPlan) async -> CleaningReport {
        var outcomes: [CleaningOutcome] = []
        outcomes.reserveCapacity(plan.items.count)

        for item in plan.items {
            // Cancellation between items keeps a large plan responsive without
            // leaving a half-deleted item.
            if Task.isCancelled { break }

            // Re-evaluate safety at the last possible moment.
            let verdict = safety.evaluate(item.url)
            if case .blocked(let reason) = verdict {
                Log.safety.error("Refused to clean protected path \(item.url.path, privacy: .public): \(reason, privacy: .public)")
                outcomes.append(CleaningOutcome(
                    id: item.id, url: item.url, size: item.size,
                    status: .blockedBySafety(reason), trashedURL: nil
                ))
                continue
            }

            // The item must still exist; skip cleanly if it vanished.
            guard fileManager.fileExists(atPath: item.url.path) else {
                outcomes.append(CleaningOutcome(
                    id: item.id, url: item.url, size: item.size,
                    status: .failed("Item no longer exists."), trashedURL: nil
                ))
                continue
            }

            do {
                switch item.action {
                case .moveToTrash:
                    var resultingURL: NSURL?
                    try fileManager.trashItem(at: item.url, resultingItemURL: &resultingURL)
                    outcomes.append(CleaningOutcome(
                        id: item.id, url: item.url, size: item.size,
                        status: .reclaimed, trashedURL: resultingURL as URL?
                    ))
                    Log.cleaning.info("Trashed \(item.url.path, privacy: .public)")

                case .deletePermanently:
                    try fileManager.removeItem(at: item.url)
                    outcomes.append(CleaningOutcome(
                        id: item.id, url: item.url, size: item.size,
                        status: .reclaimed, trashedURL: nil
                    ))
                    Log.cleaning.info("Permanently deleted \(item.url.path, privacy: .public)")
                }
            } catch {
                Log.cleaning.error("Failed to clean \(item.url.path, privacy: .public): \(error.localizedDescription, privacy: .public)")
                outcomes.append(CleaningOutcome(
                    id: item.id, url: item.url, size: item.size,
                    status: .failed(error.localizedDescription), trashedURL: nil
                ))
            }
        }

        let report = CleaningReport(outcomes: outcomes)
        Log.cleaning.notice("Cleaning finished: reclaimed \(report.reclaimedSize.formatted, privacy: .public) across \(report.reclaimedCount) item(s).")
        return report
    }

    /// Restores a previously trashed item to its original location. Powers the
    /// Undo affordance. Only works for items moved to Trash (reversible action).
    public func restore(from trashedURL: URL, to originalURL: URL) throws {
        try fileManager.moveItem(at: trashedURL, to: originalURL)
        Log.cleaning.info("Restored \(originalURL.path, privacy: .public)")
    }
}
