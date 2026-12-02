import Foundation
import Combine
import StorageCleanerCore

/// Drives duplicate detection and resolution.
@MainActor
public final class DuplicatesViewModel: ObservableObject {

    @Published public private(set) var groups: [DuplicateGroup] = []
    @Published public private(set) var progress: Double = 0
    @Published public private(set) var isRunning = false
    @Published public var keepStrategy: DuplicateKeepStrategy = .keepOldest

    private let environment: AppEnvironment
    private var task: Task<Void, Never>?

    public init(environment: AppEnvironment) {
        self.environment = environment
    }

    /// Runs SHA-256 duplicate detection over the scanned tree.
    public func detect(from result: ScanResult?) {
        guard let result else { return }
        task?.cancel()
        isRunning = true
        progress = 0
        groups = []

        let nodes = result.root.flattened()
        let detector = environment.duplicateDetector

        task = Task { [weak self] in
            do {
                let found = try await detector.findDuplicates(in: nodes) { fraction in
                    Task { @MainActor [weak self] in self?.progress = fraction }
                }
                guard !Task.isCancelled else { return }
                self?.groups = found
            } catch {
                Log.duplicates.error("Duplicate detection failed: \(error.localizedDescription, privacy: .public)")
            }
            self?.isRunning = false
        }
    }

    public func cancel() {
        task?.cancel()
        isRunning = false
    }

    public var totalReclaimable: ByteCount {
        groups.reduce(.zero) { $0 + $1.reclaimableSize }
    }

    /// Builds a plan that removes the redundant copies per the keep-strategy,
    /// respecting safety.
    public func makePlan(action: CleaningAction) -> CleaningPlan {
        var items: [CleaningItem] = []
        for group in groups {
            for node in group.filesToRemove(keeping: keepStrategy)
            where environment.safety.evaluate(node.url).isDeletable {
                items.append(CleaningItem(url: node.url, size: node.size, action: action))
            }
        }
        return CleaningPlan(items: items)
    }
}
