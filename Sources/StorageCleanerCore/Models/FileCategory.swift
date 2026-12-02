import Foundation

/// The high-level bucket a file belongs to.
///
/// Categories drive the dashboard breakdown, the sidebar filters and the smart
/// recommendations. The mapping from a file to a category is performed by
/// `FileCategorizer`, which is data-driven so new categories are cheap to add.
public enum FileCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case applications
    case documents
    case images
    case videos
    case audio
    case archives
    case diskImages          // .dmg / .iso
    case sourceCode
    case developerArtifacts  // node_modules, build/, DerivedData, venv, target ...
    case caches
    case logs
    case temporary
    case screenshots
    case downloads
    case cloudSync           // iCloud / Dropbox placeholders
    case backups
    case system
    case other

    public var id: String { rawValue }

    /// A short, human-facing label.
    public var displayName: String {
        switch self {
        case .applications:       return "Applications"
        case .documents:          return "Documents"
        case .images:             return "Images"
        case .videos:             return "Videos"
        case .audio:              return "Audio"
        case .archives:           return "Archives"
        case .diskImages:         return "Disk Images"
        case .sourceCode:         return "Source Code"
        case .developerArtifacts: return "Developer Artifacts"
        case .caches:             return "Caches"
        case .logs:               return "Logs"
        case .temporary:          return "Temporary Files"
        case .screenshots:        return "Screenshots"
        case .downloads:          return "Downloads"
        case .cloudSync:          return "Cloud Sync"
        case .backups:            return "Backups"
        case .system:             return "System"
        case .other:              return "Other"
        }
    }

    /// SF Symbol name for use in SwiftUI. Kept in the model layer so the UI has
    /// a single source of truth and stays consistent across screens.
    public var symbolName: String {
        switch self {
        case .applications:       return "app.badge"
        case .documents:          return "doc.text"
        case .images:             return "photo"
        case .videos:             return "film"
        case .audio:              return "music.note"
        case .archives:           return "archivebox"
        case .diskImages:         return "opticaldiscdrive"
        case .sourceCode:         return "chevron.left.forwardslash.chevron.right"
        case .developerArtifacts: return "hammer"
        case .caches:             return "shippingbox"
        case .logs:               return "list.bullet.rectangle"
        case .temporary:          return "clock.arrow.circlepath"
        case .screenshots:        return "camera.viewfinder"
        case .downloads:          return "arrow.down.circle"
        case .cloudSync:          return "cloud"
        case .backups:            return "externaldrive.badge.timemachine"
        case .system:             return "gearshape"
        case .other:              return "questionmark.folder"
        }
    }

    /// Whether this category is *generally* safe to offer for cleaning.
    /// This is a hint for the UI only — the real gate is `SafetyEvaluator`,
    /// which inspects the concrete path before anything is ever deleted.
    public var isTypicallyReclaimable: Bool {
        switch self {
        case .caches, .logs, .temporary, .developerArtifacts, .screenshots:
            return true
        default:
            return false
        }
    }
}
