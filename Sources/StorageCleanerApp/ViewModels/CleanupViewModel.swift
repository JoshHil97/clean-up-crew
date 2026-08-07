import Foundation
import Combine
import StorageCleanerCore

/// Drives the Cache & Developer cleanup screen: sizes the catalog of known
/// reclaimable locations and lets the user select and clean them.
@MainActor
public final class CleanupViewModel: ObservableObject {

    /// A catalog location paired with its measured size on this machine.
    /// `Sendable` because it is produced inside a `TaskGroup` and returned
    /// across the concurrency boundary.
    public struct MeasuredLocation: Identifiable, Sendable {
        public let location: ReclaimableLocation
        public let url: URL
        public let size: ByteCount
        public let exists: Bool
        public var id: String { location.id }
    }

    @Published public private(set) var measured: [MeasuredLocation] = []
    @Published public var selection: Set<String> = []
    @Published public private(set) var isMeasuring = false

    private let environment: AppEnvironment
    private let home = FileManager.default.homeDirectoryForCurrentUser

    public init(environment: AppEnvironment) {
        self.environment = environment
    }

    /// Sizes every catalog location. Each is an opaque-directory scan, run
    /// concurrently across locations for speed.
    public func measure() async {
        isMeasuring = true
        defer { isMeasuring = false }

        let locations = LocationCatalog.caches
        let scanner = environment.scanner
        let home = self.home

        // Run the per-location sizing concurrently.
        let results = await withTaskGroup(of: MeasuredLocation.self) { group -> [MeasuredLocation] in
            for location in locations {
                group.addTask {
                    let url = location.url(relativeTo: home)
                    let exists = FileManager.default.fileExists(atPath: url.path)
                    guard exists else {
                        return MeasuredLocation(location: location, url: url, size: .zero, exists: false)
                    }
                    let config = ScanConfiguration(root: url, includeHidden: true)
                    let size = (try? await scanner.scan(config, onProgress: { _ in }).root.size) ?? .zero
                    return MeasuredLocation(location: location, url: url, size: size, exists: true)
                }
            }
            var collected: [MeasuredLocation] = []
            for await item in group { collected.append(item) }
            return collected
        }

        measured = results
            .filter { $0.exists && $0.size.bytes > 0 }
            .sorted { $0.size > $1.size }
    }

    public var selectedSize: ByteCount {
        measured.filter { selection.contains($0.id) }.reduce(.zero) { $0 + $1.size }
    }

    public func toggle(_ id: String) {
        if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
    }

    /// Contents-only plan: we clean the *contents* of a cache directory rather
    /// than the directory itself, so the app keeps working afterwards. Each
    /// item is safety-checked.
    public func makePlan(action: CleaningAction = .moveToTrash) -> CleaningPlan {
        var items: [CleaningItem] = []
        for m in measured where selection.contains(m.id) {
            let children = (try? FileManager.default.contentsOfDirectory(
                at: m.url, includingPropertiesForKeys: [.totalFileAllocatedSizeKey], options: []
            )) ?? []
            for child in children where environment.safety.evaluate(child).isDeletable {
                let size = ByteCount(Int64((try? child.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0))
                items.append(CleaningItem(url: child, size: size, action: action))
            }
        }
        return CleaningPlan(items: items)
    }
}
