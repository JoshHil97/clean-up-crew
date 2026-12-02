import Foundation

/// How an item should be removed.
public enum CleaningAction: String, Sendable, CaseIterable, Identifiable {
    /// Move to the user's Trash — reversible. The default and strongly
    /// preferred action.
    case moveToTrash
    /// Delete permanently. Requires an extra confirmation in the UI and is
    /// never the default.
    case deletePermanently

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .moveToTrash:      return "Move to Trash"
        case .deletePermanently: return "Delete Permanently"
        }
    }

    public var isReversible: Bool { self == .moveToTrash }
}

/// A single item the user has chosen to clean.
public struct CleaningItem: Identifiable, Sendable {
    public let id: UUID
    public let url: URL
    public let size: ByteCount
    public let action: CleaningAction

    public init(id: UUID = UUID(), url: URL, size: ByteCount, action: CleaningAction) {
        self.id = id
        self.url = url
        self.size = size
        self.action = action
    }
}

/// A vetted batch of removals. A plan only ever contains items the user
/// explicitly selected and confirmed; building one does not delete anything.
public struct CleaningPlan: Sendable {
    public let items: [CleaningItem]

    public init(items: [CleaningItem]) {
        self.items = items
    }

    public var totalSize: ByteCount {
        items.reduce(.zero) { $0 + $1.size }
    }

    public var isEmpty: Bool { items.isEmpty }
}

/// Per-item outcome after execution.
public struct CleaningOutcome: Identifiable, Sendable {
    public enum Status: Sendable, Equatable {
        case reclaimed              // moved to trash or deleted successfully
        case blockedBySafety(String)
        case failed(String)
    }
    public let id: UUID
    public let url: URL
    public let size: ByteCount
    public let status: Status
    /// For reversible actions, where the item now lives (Trash URL) so the UI
    /// can offer Undo.
    public let trashedURL: URL?

    public init(id: UUID, url: URL, size: ByteCount, status: Status, trashedURL: URL?) {
        self.id = id
        self.url = url
        self.size = size
        self.status = status
        self.trashedURL = trashedURL
    }
}

/// Summary returned to the UI after a cleaning run.
public struct CleaningReport: Sendable {
    public let outcomes: [CleaningOutcome]

    public init(outcomes: [CleaningOutcome]) {
        self.outcomes = outcomes
    }

    public var reclaimedSize: ByteCount {
        outcomes.filter { $0.status == .reclaimed }.reduce(.zero) { $0 + $1.size }
    }
    public var reclaimedCount: Int {
        outcomes.filter { $0.status == .reclaimed }.count
    }
    public var failures: [CleaningOutcome] {
        outcomes.filter { if case .reclaimed = $0.status { return false } else { return true } }
    }
    /// Items that can be restored (were trashed, not permanently deleted).
    public var undoableItems: [CleaningOutcome] {
        outcomes.filter { $0.trashedURL != nil }
    }
}
