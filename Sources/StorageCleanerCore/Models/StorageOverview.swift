import Foundation

/// A single volume mounted on the system (internal disk, external drive, USB,
/// or network share).
public struct VolumeInfo: Identifiable, Hashable, Sendable {
    public var id: URL { url }

    public let url: URL
    public let name: String
    public let totalCapacity: ByteCount
    public let availableCapacity: ByteCount
    public let isRemovable: Bool
    public let isInternal: Bool
    public let isNetwork: Bool

    public var usedCapacity: ByteCount {
        ByteCount(totalCapacity.bytes - availableCapacity.bytes)
    }

    public var usedFraction: Double {
        usedCapacity.fraction(of: totalCapacity)
    }

    public init(
        url: URL,
        name: String,
        totalCapacity: ByteCount,
        availableCapacity: ByteCount,
        isRemovable: Bool,
        isInternal: Bool,
        isNetwork: Bool
    ) {
        self.url = url
        self.name = name
        self.totalCapacity = totalCapacity
        self.availableCapacity = availableCapacity
        self.isRemovable = isRemovable
        self.isInternal = isInternal
        self.isNetwork = isNetwork
    }
}

/// One slice of the storage breakdown shown on the dashboard.
public struct CategoryUsage: Identifiable, Hashable, Sendable {
    public var id: FileCategory { category }
    public let category: FileCategory
    public let size: ByteCount
    public let itemCount: Int

    public init(category: FileCategory, size: ByteCount, itemCount: Int) {
        self.category = category
        self.size = size
        self.itemCount = itemCount
    }
}

/// The top-level snapshot rendered by the dashboard: capacity plus a
/// category breakdown.
public struct StorageOverview: Sendable {
    public let volume: VolumeInfo
    public let categoryUsage: [CategoryUsage]
    public let capturedAt: Date

    public init(volume: VolumeInfo, categoryUsage: [CategoryUsage], capturedAt: Date = Date()) {
        self.volume = volume
        self.categoryUsage = categoryUsage
        self.capturedAt = capturedAt
    }

    /// Category slices sorted largest-first, the order the dashboard displays.
    public var breakdownBySize: [CategoryUsage] {
        categoryUsage.sorted { $0.size > $1.size }
    }
}
