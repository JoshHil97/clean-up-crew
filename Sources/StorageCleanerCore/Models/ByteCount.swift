import Foundation

/// A type-safe wrapper around a number of bytes.
///
/// Using a dedicated value type (instead of a bare `Int64`) prevents the class
/// of bugs where a byte count is accidentally added to a file count, a
/// millisecond timestamp, or a percentage. It also gives us a single, tested
/// place to format human-readable sizes.
public struct ByteCount: Hashable, Comparable, Codable, Sendable {

    /// The underlying number of bytes. Always non-negative.
    public let bytes: Int64

    public init(_ bytes: Int64) {
        // A negative size is never meaningful for storage and almost always
        // indicates an arithmetic mistake upstream, so we clamp to zero.
        self.bytes = max(0, bytes)
    }

    public static let zero = ByteCount(0)

    // MARK: Convenience constructors

    public static func kilobytes(_ value: Double) -> ByteCount { ByteCount(Int64(value * 1_000)) }
    public static func megabytes(_ value: Double) -> ByteCount { ByteCount(Int64(value * 1_000_000)) }
    public static func gigabytes(_ value: Double) -> ByteCount { ByteCount(Int64(value * 1_000_000_000)) }

    // MARK: Arithmetic

    public static func + (lhs: ByteCount, rhs: ByteCount) -> ByteCount {
        // Saturating addition: never overflow a summed directory tree.
        let (sum, overflow) = lhs.bytes.addingReportingOverflow(rhs.bytes)
        return ByteCount(overflow ? .max : sum)
    }

    public static func += (lhs: inout ByteCount, rhs: ByteCount) {
        lhs = lhs + rhs
    }

    public static func < (lhs: ByteCount, rhs: ByteCount) -> Bool {
        lhs.bytes < rhs.bytes
    }

    // MARK: Formatting

    /// The fraction (0...1) this count represents of `total`.
    public func fraction(of total: ByteCount) -> Double {
        guard total.bytes > 0 else { return 0 }
        return Double(bytes) / Double(total.bytes)
    }

    /// Human-readable, macOS-consistent size string, e.g. "1.2 GB".
    ///
    /// Uses `ByteCountFormatter` so the output matches what Finder and the
    /// rest of macOS display (decimal, base-1000 units).
    public var formatted: String {
        ByteCount.formatter.string(fromByteCount: bytes)
    }

    private static let formatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.countStyle = .file
        f.allowsNonnumericFormatting = false
        return f
    }()
}

extension ByteCount: CustomStringConvertible {
    public var description: String { formatted }
}
