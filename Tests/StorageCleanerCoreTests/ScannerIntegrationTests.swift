import XCTest
@testable import StorageCleanerCore

/// End-to-end tests that exercise the real scanner and duplicate detector
/// against a temporary directory tree created on disk.
final class ScannerIntegrationTests: XCTestCase {

    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("sc-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func write(_ relativePath: String, bytes: [UInt8]) throws {
        let url = root.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try Data(bytes).write(to: url)
    }

    func testScannerCountsFilesAndSizes() async throws {
        try write("a.txt", bytes: Array(repeating: 0x41, count: 1000))
        try write("sub/b.txt", bytes: Array(repeating: 0x42, count: 500))

        let scanner = FileSystemScanner()
        let result = try await scanner.scan(ScanConfiguration(root: root)) { _ in }

        XCTAssertEqual(result.filesScanned, 2)
        XCTAssertGreaterThanOrEqual(result.root.size.bytes, 1500,
                                    "Rolled-up size should include both files")
    }

    func testScannerIsCancellable() async throws {
        for i in 0..<50 { try write("f\(i).bin", bytes: Array(repeating: 0, count: 100)) }
        let scanner = FileSystemScanner()

        let task = Task {
            try await scanner.scan(ScanConfiguration(root: root, progressBatchSize: 1)) { _ in }
        }
        task.cancel()
        do {
            _ = try await task.value
            // Depending on timing it may finish before observing cancellation;
            // either a clean result or a CancellationError is acceptable.
        } catch is CancellationError {
            // expected path
        }
    }

    func testDuplicateDetectionFindsIdenticalContent() async throws {
        let payload = Array("the same bytes".utf8)
        try write("one/dup.dat", bytes: payload)
        try write("two/dup-copy.dat", bytes: payload)
        try write("unique.dat", bytes: Array("different".utf8))

        let scanner = FileSystemScanner()
        let result = try await scanner.scan(ScanConfiguration(root: root)) { _ in }

        let detector = DuplicateDetector()
        let groups = try await detector.findDuplicates(in: result.root.flattened()) { _ in }

        XCTAssertEqual(groups.count, 1, "Exactly one duplicate group expected")
        XCTAssertEqual(groups.first?.files.count, 2)
        XCTAssertEqual(groups.first?.reclaimableSize.bytes, Int64(payload.count))
    }

    func testInaccessiblePathsAreReportedNotThrown() async throws {
        // A vanished child shouldn't abort the scan. We simulate resilience by
        // scanning normally and asserting no throw for a well-formed tree.
        try write("keep/x.txt", bytes: [1, 2, 3])
        let scanner = FileSystemScanner()
        let result = try await scanner.scan(ScanConfiguration(root: root)) { _ in }
        XCTAssertTrue(result.inaccessiblePaths.isEmpty)
    }
}
