import XCTest
@testable import StorageCleanerCore

final class SearchAndReportTests: XCTestCase {

    private func node(_ name: String, size: Int64, category: FileCategory) -> FileNode {
        let n = FileNode(url: URL(fileURLWithPath: "/root/\(name)"), name: name,
                         isDirectory: false, size: ByteCount(size), fileCount: 1,
                         modifiedAt: Date())
        n.category = category
        return n
    }

    private func tree() -> FileNode {
        let root = FileNode(url: URL(fileURLWithPath: "/root"), name: "root", isDirectory: true)
        let items = [
            node("movie.mov", size: 2_000_000_000, category: .videos),
            node("notes.txt", size: 2_000, category: .documents),
            node("cache.bin", size: 300_000_000, category: .caches),
            node("photo.png", size: 4_000_000, category: .images)
        ]
        for i in items { i.parent = root; root.children.append(i) }
        return root
    }

    // MARK: Search

    func testSearchByExtension() {
        let results = SearchEngine().search(SearchQuery(fileExtension: "mov"), in: tree())
        XCTAssertEqual(results.map(\.name), ["movie.mov"])
    }

    func testSearchByMinSize() {
        let results = SearchEngine().search(SearchQuery(minSize: .megabytes(100)), in: tree())
        XCTAssertEqual(Set(results.map(\.name)), ["movie.mov", "cache.bin"])
    }

    func testSearchByRegex() {
        let results = SearchEngine().search(SearchQuery(regexPattern: #"^photo\.png$"#), in: tree())
        XCTAssertEqual(results.map(\.name), ["photo.png"])
    }

    func testSearchByCategory() {
        let results = SearchEngine().search(SearchQuery(category: .caches), in: tree())
        XCTAssertEqual(results.map(\.name), ["cache.bin"])
    }

    // MARK: Report export

    func testCSVExportHasHeaderAndRows() throws {
        let result = ScanResult(root: tree(), filesScanned: 4, directoriesScanned: 1,
                                inaccessiblePaths: [], duration: 0.1)
        let data = try ReportExporter().export(result, as: .csv)
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.hasPrefix("path,size_bytes,category,is_directory,modified"))
        XCTAssertTrue(text.contains("movie.mov"))
    }

    func testJSONExportIsValid() throws {
        let result = ScanResult(root: tree(), filesScanned: 4, directoriesScanned: 1,
                                inaccessiblePaths: [], duration: 0.1)
        let data = try ReportExporter().export(result, as: .json)
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        XCTAssertEqual(object?["filesScanned"] as? Int, 4)
    }

    // MARK: Recommendations

    func testRecommendationsPrioritiseLargestSavings() {
        let result = ScanResult(root: tree(), filesScanned: 4, directoriesScanned: 1,
                                inaccessiblePaths: [], duration: 0.1)
        let recs = RecommendationEngine().recommendations(from: result)
        XCTAssertFalse(recs.isEmpty)
        // Savings must be in non-increasing order within the same impact tier.
        for (a, b) in zip(recs, recs.dropFirst()) where a.impact == b.impact {
            XCTAssertGreaterThanOrEqual(a.estimatedSavings.bytes, b.estimatedSavings.bytes)
        }
    }
}
