import Foundation

/// A progress sample emitted periodically during a scan.
///
/// Progress for a full-disk scan cannot be a true percentage (the total is
/// unknown until the walk finishes), so we report absolute counters and let the
/// UI show an indeterminate bar with live figures — honest rather than a fake
/// progress bar that jumps to 90% and stalls.
public struct ScanProgress: Sendable, Equatable {
    public let filesScanned: Int
    public let directoriesScanned: Int
    public let bytesAccumulated: ByteCount
    public let currentPath: String?

    public init(
        filesScanned: Int,
        directoriesScanned: Int,
        bytesAccumulated: ByteCount,
        currentPath: String?
    ) {
        self.filesScanned = filesScanned
        self.directoriesScanned = directoriesScanned
        self.bytesAccumulated = bytesAccumulated
        self.currentPath = currentPath
    }

    public static let idle = ScanProgress(
        filesScanned: 0,
        directoriesScanned: 0,
        bytesAccumulated: .zero,
        currentPath: nil
    )
}

/// The terminal result of a scan.
public struct ScanResult: Sendable {
    public let root: FileNode
    public let filesScanned: Int
    public let directoriesScanned: Int
    /// Paths the scanner could not read (permission denied, vanished mid-scan).
    /// Surfaced to the user rather than silently swallowed.
    public let inaccessiblePaths: [String]
    public let duration: TimeInterval

    public init(
        root: FileNode,
        filesScanned: Int,
        directoriesScanned: Int,
        inaccessiblePaths: [String],
        duration: TimeInterval
    ) {
        self.root = root
        self.filesScanned = filesScanned
        self.directoriesScanned = directoriesScanned
        self.inaccessiblePaths = inaccessiblePaths
        self.duration = duration
    }
}
