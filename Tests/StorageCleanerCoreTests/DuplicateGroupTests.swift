import XCTest
@testable import StorageCleanerCore

final class DuplicateGroupTests: XCTestCase {

    private func file(_ name: String, size: Int64, modified: Date) -> FileNode {
        FileNode(url: URL(fileURLWithPath: "/root/\(name)"), name: name,
                 isDirectory: false, size: ByteCount(size), fileCount: 1, modifiedAt: modified)
    }

    func testGroupOrdersOldestFirst() {
        let now = Date()
        let newer = file("new.bin", size: 100, modified: now)
        let older = file("old.bin", size: 100, modified: now.addingTimeInterval(-1000))
        let group = DuplicateGroup(contentHash: "abc", files: [newer, older])
        XCTAssertEqual(group.oldest?.name, "old.bin")
        XCTAssertEqual(group.newest?.name, "new.bin")
    }

    func testReclaimableSizeIsAllButOneCopy() {
        let now = Date()
        let files = (0..<3).map { file("f\($0)", size: 500, modified: now.addingTimeInterval(Double($0))) }
        let group = DuplicateGroup(contentHash: "abc", files: files)
        XCTAssertEqual(group.reclaimableSize.bytes, 1000, "3 copies of 500B -> reclaim 2*500")
    }

    func testKeepNewestRemovesAllButNewest() {
        let now = Date()
        let a = file("a", size: 10, modified: now.addingTimeInterval(0))
        let b = file("b", size: 10, modified: now.addingTimeInterval(10))
        let c = file("c", size: 10, modified: now.addingTimeInterval(20))
        let group = DuplicateGroup(contentHash: "h", files: [a, b, c])
        let removed = group.filesToRemove(keeping: .keepNewest).map(\.name)
        XCTAssertEqual(Set(removed), ["a", "b"])
    }

    func testKeepOldestRemovesAllButOldest() {
        let now = Date()
        let a = file("a", size: 10, modified: now.addingTimeInterval(0))
        let b = file("b", size: 10, modified: now.addingTimeInterval(10))
        let group = DuplicateGroup(contentHash: "h", files: [a, b])
        let removed = group.filesToRemove(keeping: .keepOldest).map(\.name)
        XCTAssertEqual(removed, ["b"])
    }

    func testSingletonGroupRemovesNothing() {
        let group = DuplicateGroup(contentHash: "h", files: [file("only", size: 10, modified: Date())])
        XCTAssertTrue(group.filesToRemove(keeping: .keepNewest).isEmpty)
        XCTAssertEqual(group.reclaimableSize, .zero)
    }
}
