import Foundation

/// Preset size filters for the Large File Finder.
public enum SizeThreshold: Hashable, Identifiable, CaseIterable, Sendable {
    case mb100
    case mb500
    case gb1
    case gb5
    case custom(ByteCount)

    public var id: String {
        switch self {
        case .mb100: return "100mb"
        case .mb500: return "500mb"
        case .gb1:   return "1gb"
        case .gb5:   return "5gb"
        case .custom(let b): return "custom-\(b.bytes)"
        }
    }

    public var minimum: ByteCount {
        switch self {
        case .mb100: return .megabytes(100)
        case .mb500: return .megabytes(500)
        case .gb1:   return .gigabytes(1)
        case .gb5:   return .gigabytes(5)
        case .custom(let b): return b
        }
    }

    public var label: String {
        switch self {
        case .mb100: return "> 100 MB"
        case .mb500: return "> 500 MB"
        case .gb1:   return "> 1 GB"
        case .gb5:   return "> 5 GB"
        case .custom(let b): return "> \(b.formatted)"
        }
    }

    /// `allCases` covers the presets; a custom value is user-supplied.
    public static var allCases: [SizeThreshold] { [.mb100, .mb500, .gb1, .gb5] }
}

/// Sort keys for the Large File Finder and search results.
public enum FileSortKey: String, CaseIterable, Identifiable, Sendable {
    case size
    case age
    case name
    case location
    case fileExtension
    case lastAccessed
    case modifiedDate

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .size:         return "Size"
        case .age:          return "Age"
        case .name:         return "Name"
        case .location:     return "Location"
        case .fileExtension: return "Extension"
        case .lastAccessed: return "Last Accessed"
        case .modifiedDate: return "Modified Date"
        }
    }
}
