import XCTest
@testable import StorageCleanerCore

final class ByteCountTests: XCTestCase {

    func testNegativeIsClampedToZero() {
        XCTAssertEqual(ByteCount(-100).bytes, 0)
    }

    func testAdditionAccumulates() {
        let sum = ByteCount(100) + ByteCount(250)
        XCTAssertEqual(sum.bytes, 350)
    }

    func testAdditionSaturatesInsteadOfOverflowing() {
        let big = ByteCount(.max)
        let sum = big + ByteCount(1_000)
        XCTAssertEqual(sum.bytes, .max, "Summing past Int64.max must saturate, not wrap negative")
    }

    func testFractionOfZeroTotalIsZero() {
        XCTAssertEqual(ByteCount(500).fraction(of: .zero), 0)
    }

    func testFractionIsProportional() {
        XCTAssertEqual(ByteCount(50).fraction(of: ByteCount(200)), 0.25, accuracy: 0.0001)
    }

    func testComparableOrdering() {
        XCTAssertTrue(ByteCount(1) < ByteCount(2))
        XCTAssertEqual([ByteCount(3), ByteCount(1), ByteCount(2)].sorted(),
                       [ByteCount(1), ByteCount(2), ByteCount(3)])
    }

    func testConvenienceConstructors() {
        XCTAssertEqual(ByteCount.megabytes(1).bytes, 1_000_000)
        XCTAssertEqual(ByteCount.gigabytes(2).bytes, 2_000_000_000)
    }
}
