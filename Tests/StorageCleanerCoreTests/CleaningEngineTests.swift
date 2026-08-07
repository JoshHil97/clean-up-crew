import XCTest
@testable import StorageCleanerCore

final class CleaningEngineTests: XCTestCase {

    /// A protected path must be refused by the engine even if it somehow makes
    /// it into a plan — the last line of defence.
    func testEngineRefusesProtectedPath() async {
        let engine = CleaningEngine()
        let item = CleaningItem(url: URL(fileURLWithPath: "/System/Library/Fonts"),
                                size: ByteCount(1), action: .deletePermanently)
        let report = await engine.perform(CleaningPlan(items: [item]))

        XCTAssertEqual(report.reclaimedCount, 0)
        guard case .blockedBySafety = report.outcomes.first?.status else {
            return XCTFail("Protected path must be blocked by the engine")
        }
    }

    func testEngineTrashesRealFile() async throws {
        // Create a throwaway file we can safely trash.
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("sc-clean-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let file = dir.appendingPathComponent("junk.txt")
        try Data("delete me".utf8).write(to: file)

        let engine = CleaningEngine()
        let item = CleaningItem(url: file, size: ByteCount(9), action: .moveToTrash)
        let report = await engine.perform(CleaningPlan(items: [item]))

        XCTAssertEqual(report.reclaimedCount, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path),
                       "File should no longer be at its original location")
        // It should now live in the Trash; clean it up if we can find it.
        if let trashed = report.undoableItems.first?.trashedURL {
            try? FileManager.default.removeItem(at: trashed)
        }
    }

    func testMissingFileReportedAsFailure() async {
        let engine = CleaningEngine()
        let ghost = FileManager.default.temporaryDirectory
            .appendingPathComponent("does-not-exist-\(UUID().uuidString)")
        let item = CleaningItem(url: ghost, size: ByteCount(1), action: .moveToTrash)
        let report = await engine.perform(CleaningPlan(items: [item]))
        guard case .failed = report.outcomes.first?.status else {
            return XCTFail("A vanished file should be reported as failed, not reclaimed")
        }
    }
}
