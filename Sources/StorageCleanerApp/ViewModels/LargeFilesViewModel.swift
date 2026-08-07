import Foundation
import Combine
import StorageCleanerCore

/// Drives the Large File Finder: filtering, sorting, selection and building a
/// safety-checked cleaning plan.
@MainActor
public final class LargeFilesViewModel: ObservableObject {

    @Published public var threshold: SizeThreshold = .mb100
    @Published public var sortKey: FileSortKey = .size
    @Published public var selection: Set<UUID> = []
    @Published public private(set) var files: [FileNode] = []

    private let environment: AppEnvironment

    public init(environment: AppEnvironment) {
        self.environment = environment
    }

    /// Recomputes the visible list from a scan result and the current filters.
    public func refresh(from result: ScanResult?) {
        guard let result else { files = []; return }
        let large = NodeAnalysis.largeFiles(in: result.root, minimum: threshold.minimum)
        files = NodeAnalysis.sort(large, by: sortKey)
    }

    /// Safety verdict for a node, so the UI can badge/disable protected items.
    public func verdict(for node: FileNode) -> SafetyVerdict {
        environment.safety.evaluate(node.url)
    }

    public var selectedFiles: [FileNode] {
        files.filter { selection.contains($0.id) }
    }

    public var selectedSize: ByteCount {
        selectedFiles.reduce(.zero) { $0 + $1.size }
    }

    /// Builds a plan from the current selection, dropping anything the safety
    /// evaluator blocks (defence in depth — the engine re-checks too).
    public func makePlan(action: CleaningAction) -> CleaningPlan {
        let items = selectedFiles.compactMap { node -> CleaningItem? in
            guard environment.safety.evaluate(node.url).isDeletable else { return nil }
            return CleaningItem(url: node.url, size: node.size, action: action)
        }
        return CleaningPlan(items: items)
    }

    public func toggle(_ node: FileNode) {
        if selection.contains(node.id) { selection.remove(node.id) }
        else { selection.insert(node.id) }
    }
}
