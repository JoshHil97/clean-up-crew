import XCTest
@testable import StorageCleanerCore

/// The safety rules are the single most important thing to get right, so they
/// get the most exhaustive coverage. All checks are pure string logic, so no
/// disk access is required.
final class SafetyEvaluatorTests: XCTestCase {

    private let evaluator = SafetyEvaluator()

    private func verdict(_ path: String) -> SafetyVerdict {
        evaluator.evaluate(URL(fileURLWithPath: path))
    }

    func testSystemRootsAreBlocked() {
        for path in ["/System", "/System/Library/Frameworks", "/usr/bin", "/bin/ls", "/sbin/reboot"] {
            XCTAssertFalse(verdict(path).isDeletable, "\(path) must be blocked")
        }
    }

    func testFilesystemRootIsBlocked() {
        XCTAssertFalse(verdict("/").isDeletable)
    }

    func testUsersRootIsBlocked() {
        XCTAssertFalse(verdict("/Users").isDeletable)
    }

    func testPhotoLibraryIsBlocked() {
        let path = "/Users/alex/Pictures/Photos Library.photoslibrary"
        XCTAssertFalse(verdict(path).isDeletable, "Photo libraries are irreplaceable")
    }

    func testKeychainIsBlocked() {
        XCTAssertFalse(verdict("/Users/alex/Library/Keychains/login.keychain-db").isDeletable)
    }

    func testMailIsBlocked() {
        XCTAssertFalse(verdict("/Users/alex/Library/Mail/V10/inbox.mbox").isDeletable)
    }

    func testEnvFileRequiresExplicitConsent() {
        let v = verdict("/Users/alex/project/.env")
        XCTAssertTrue(v.isDeletable)
        XCTAssertTrue(v.needsExplicitConsent, ".env holds secrets and must warn")
    }

    func testDocumentsRequireExplicitConsent() {
        let v = verdict("/Users/alex/Documents/thesis.pdf")
        XCTAssertTrue(v.needsExplicitConsent)
    }

    func testBrowserCookiesRequireExplicitConsent() {
        let v = verdict("/Users/alex/Library/Application Support/Google/Chrome/Default/Cookies")
        XCTAssertTrue(v.needsExplicitConsent, "Deleting cookies logs the user out")
    }

    func testOrdinaryCacheIsAllowed() {
        let v = verdict("/Users/alex/Library/Caches/com.example.app/blob.dat")
        XCTAssertEqual(v, .allowed)
    }

    func testDerivedDataIsAllowed() {
        let v = verdict("/Users/alex/Library/Developer/Xcode/DerivedData/App-abc/Build")
        XCTAssertTrue(v.isDeletable)
        XCTAssertFalse(v.needsExplicitConsent)
    }

    func testProtectionSurvivesPathTraversal() {
        // A crafted `..` that resolves back into /System must still be blocked.
        let v = verdict("/Users/alex/../../System/Library/thing")
        XCTAssertFalse(v.isDeletable, "Standardised path lands in /System and must be blocked")
    }
}
