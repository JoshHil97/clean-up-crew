import Foundation
import Combine
import StorageCleanerCore

/// Drives the Dashboard: capacity figures, the category breakdown, and the
/// prioritised recommendations.
@MainActor
public final class DashboardViewModel: ObservableObject {

    @Published public private(set) var volumes: [VolumeInfo] = []
    @Published public private(set) var selectedVolume: VolumeInfo?
    @Published public private(set) var breakdown: [CategoryUsage] = []
    @Published public private(set) var recommendations: [Recommendation] = []
    @Published public private(set) var isLoading = false
    @Published public var errorMessage: String?

    private let environment: AppEnvironment

    public init(environment: AppEnvironment) {
        self.environment = environment
    }

    /// Loads the mounted volumes and the primary volume's capacity instantly.
    public func loadVolumes() {
        do {
            volumes = try environment.inspector.mountedVolumes()
            selectedVolume = volumes.first(where: { $0.isInternal }) ?? volumes.first
        } catch {
            errorMessage = "Couldn't read mounted volumes: \(error.localizedDescription)"
        }
    }

    /// Derives the breakdown and recommendations from a completed scan.
    /// Reusing the shared scan avoids a second traversal of the disk.
    public func update(from result: ScanResult) {
        var totals: [FileCategory: (ByteCount, Int)] = [:]
        for node in result.root.flattened() where !node.isDirectory {
            let category = node.category ?? .other
            var entry = totals[category] ?? (.zero, 0)
            entry.0 += node.size
            entry.1 += 1
            totals[category] = entry
        }
        breakdown = totals
            .map { CategoryUsage(category: $0.key, size: $0.value.0, itemCount: $0.value.1) }
            .sorted { $0.size > $1.size }

        recommendations = environment.recommendations.recommendations(from: result)
    }

    public var totalReclaimable: ByteCount {
        recommendations.reduce(.zero) { $0 + $1.estimatedSavings }
    }
}
