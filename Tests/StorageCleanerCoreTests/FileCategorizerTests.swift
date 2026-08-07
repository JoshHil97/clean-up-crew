import XCTest
@testable import StorageCleanerCore

final class FileCategorizerTests: XCTestCase {

    private let categorizer = FileCategorizer()

    private func category(_ path: String, isDir: Bool = false) -> FileCategory {
        categorizer.category(for: URL(fileURLWithPath: path), isDirectory: isDir)
    }

    func testImagesByExtension() {
        XCTAssertEqual(category("/x/photo.HEIC"), .images)
        XCTAssertEqual(category("/x/pic.png"), .images)
    }

    func testVideosByExtension() {
        XCTAssertEqual(category("/x/clip.mov"), .videos)
        XCTAssertEqual(category("/x/movie.mkv"), .videos)
    }

    func testDiskImagesBeatArchives() {
        XCTAssertEqual(category("/x/installer.dmg"), .diskImages)
        XCTAssertEqual(category("/x/ubuntu.iso"), .diskImages)
    }

    func testArchives() {
        XCTAssertEqual(category("/x/bundle.zip"), .archives)
        XCTAssertEqual(category("/x/data.tar.gz"), .archives)
    }

    func testSourceCode() {
        XCTAssertEqual(category("/x/main.swift"), .sourceCode)
        XCTAssertEqual(category("/x/index.ts"), .sourceCode)
    }

    func testNodeModulesDirectoryIsDeveloperArtifact() {
        XCTAssertEqual(category("/proj/node_modules", isDir: true), .developerArtifacts)
        XCTAssertEqual(category("/proj/DerivedData", isDir: true), .developerArtifacts)
    }

    func testCacheByPath() {
        XCTAssertEqual(category("/Users/a/Library/Caches/foo/bar.bin"), .caches)
    }

    func testLogsByExtensionAndPath() {
        XCTAssertEqual(category("/Users/a/Library/Logs/app.txt"), .logs)
        XCTAssertEqual(category("/x/output.log"), .logs)
    }

    func testScreenshotDetection() {
        XCTAssertEqual(category("/Users/a/Desktop/Screenshot 2024-01-01.png"), .screenshots)
        XCTAssertEqual(category("/Users/a/Desktop/Screen Shot 2020.png"), .screenshots)
    }

    func testAppBundleDirectory() {
        XCTAssertEqual(category("/Applications/Foo.app", isDir: true), .applications)
    }

    func testUnknownFallsBackToOther() {
        XCTAssertEqual(category("/x/mysteryfile.zzz"), .other)
    }
}
