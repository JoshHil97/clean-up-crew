import XCTest
@testable import StorageCleanerCore

/// Builds a synthetic tree in memory so the analysis queries can be tested
/// deterministically without touching the file system.
final class NodeAnalysisTests: XCTestCase {

    private func file(_ name: String, size: Int64, modified: Date? = nil) -> FileNode {
        FileNode(url: URL(fileURLWithPath: "/root/\(name)"), name: name,
                 isDirectory: false, size: ByteCount(size), fileCount: 1, modifiedAt: modified)
    }

    private func makeTree() -> FileNode {
        let root = FileNode(url: URL(fileURLWithPath: "/root"), name: "root", isDirectory: true)
        let big = file("big.mov", size: 2_000_000_000)
        let small = file("small.txt", size: 10)
        let zero = file("empty.dat", size: 0)
        let emptyDir = FileNode(url: URL(fileURLWithPath: "/root/emptydir"), name: "emptydir",
                                isDirectory: true, fileCount: 0)
        for child in [big, small, zero, emptyDir] { child.parent = root; root.children.append(child) }
        return root
    }

    func testLargeFilesFilterAndSort() {
        let large = NodeAnalysis.largeFiles(in: makeTree(), minimum: .megabytes(100))
        XCTAssertEqual(large.count, 1)
        XCTAssertEqual(large.first?.name, "big.mov")
    }

    func testZeroByteFiles() {
        let zeros = NodeAnalysis.zeroByteFiles(in: makeTree())
        XCTAssertEqual(zeros.map(\.name), ["empty.dat"])
    }

    func testEmptyFolders() {
        let empties = NodeAnalysis.emptyFolders(in: makeTree())
        XCTAssertEqual(empties.map(\.name), ["emptydir"])
    }

    func testOldFiles() {
        let now = Date()
        let old = file("ancient.log", size: 5, modified: now.addingTimeInterval(-400 * 86_400))
        let fresh = file("today.log", size: 5, modified: now)
        let root = FileNode(url: URL(fileURLWithPath: "/r"), name: "r", isDirectory: true, children: [])
        for c in [old, fresh] { c.parent = root; root.children.append(c) }

        let result = NodeAnalysis.oldFiles(in: root, olderThanDays: 365, now: now)
        XCTAssertEqual(result.map(\.name), ["ancient.log"])
    }

    func testSortBySizeDescendingByDefault() {
        let nodes = [file("a", size: 1), file("b", size: 3), file("c", size: 2)]
        let sorted = NodeAnalysis.sort(nodes, by: .size)
        XCTAssertEqual(sorted.map(\.name), ["b", "c", "a"])
    }
}
