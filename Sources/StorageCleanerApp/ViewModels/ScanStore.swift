import Foundation
import Combine
import StorageCleanerCore

/// Shared, app-wide scan state.
///
/// A full-disk scan is expensive, so the app runs it *once* and shares the
/// resulting tree across every screen (dashboard, large files, duplicates,
/// search) through this store rather than rescanning per-tab. It owns the
/// scanning `Task` so it can be cancelled, and publishes live progress.
///
/// `@MainActor` because it drives the UI; the heavy work happens inside the
/// `FileSystemScanner` actor and only the published snapshots hop back to the
/// main actor.
@MainActor
public final class ScanStore: ObservableObject {

    public enum State: Equatable {
        case idle
        case scanning(ScanProgress)
        case completed(fileCount: Int, total: ByteCount)
        case failed(String)
    }

    @Published public private(set) var state: State = .idle
    @Published public private(set) var result: ScanResult?

    private let environment: AppEnvironment
    private var scanTask: Task<Void, Never>?

    public init(environment: AppEnvironment) {
        self.environment = environment
    }

    public var isScanning: Bool {
        if case .scanning = state { return true }
        return false
    }

    /// Starts (or restarts) a scan of `root`. Cancels any in-flight scan first.
    public func scan(root: URL, configuration: ScanConfiguration? = nil) {
        scanTask?.cancel()
        state = .scanning(.idle)
        result = nil

        let config = configuration ?? ScanConfiguration(root: root)
        let scanner = environment.scanner

        scanTask = Task { [weak self] in
            do {
                let scanResult = try await scanner.scan(config) { progress in
                    // Progress arrives off the main actor; hop back to publish.
                    Task { @MainActor [weak self] in
                        guard let self, self.isScanning else { return }
                        self.state = .scanning(progress)
                    }
                }
                guard !Task.isCancelled else { return }
                self?.result = scanResult
                self?.state = .completed(
                    fileCount: scanResult.filesScanned,
                    total: scanResult.root.size
                )
            } catch is CancellationError {
                self?.state = .idle
            } catch {
                self?.state = .failed(error.localizedDescription)
                Log.ui.error("Scan failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    public func cancel() {
        scanTask?.cancel()
        scanTask = nil
        state = .idle
    }
}
