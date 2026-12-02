import SwiftUI
import StorageCleanerCore

/// User preferences, persisted to `UserDefaults`.
///
/// Backs the Preferences window: appearance, ignore lists, and default
/// behaviours. Kept as an `ObservableObject` so changes propagate live to the
/// UI, and mirrored into `UserDefaults` on every mutation.
public final class PreferencesStore: ObservableObject {

    public enum Appearance: String, CaseIterable, Identifiable {
        case system, light, dark
        public var id: String { rawValue }
        public var label: String { rawValue.capitalized }
        public var colorScheme: ColorScheme? {
            switch self {
            case .system: return nil
            case .light:  return .light
            case .dark:   return .dark
            }
        }
    }

    @AppStorage("appearance") private var appearanceRaw: String = Appearance.system.rawValue
    @AppStorage("confirmPermanentDelete") public var confirmPermanentDelete: Bool = true
    @AppStorage("defaultToTrash") public var defaultToTrash: Bool = true
    @AppStorage("ignoredExtensionsCSV") private var ignoredExtensionsCSV: String = ""
    @AppStorage("ignoredPathsNewlineSeparated") private var ignoredPathsRaw: String = ""

    public var appearance: Appearance {
        get { Appearance(rawValue: appearanceRaw) ?? .system }
        set { appearanceRaw = newValue.rawValue; objectWillChange.send() }
    }

    public var ignoredExtensions: Set<String> {
        Set(ignoredExtensionsCSV
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            .filter { !$0.isEmpty })
    }

    public var ignoredPaths: Set<String> {
        Set(ignoredPathsRaw
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty })
    }

    public var ignoredExtensionsText: String {
        get { ignoredExtensionsCSV }
        set { ignoredExtensionsCSV = newValue; objectWillChange.send() }
    }

    public var ignoredPathsText: String {
        get { ignoredPathsRaw }
        set { ignoredPathsRaw = newValue; objectWillChange.send() }
    }

    public init() {}

    /// Builds a scan configuration for `root` honouring the user's ignore lists.
    public func scanConfiguration(for root: URL) -> ScanConfiguration {
        ScanConfiguration(
            root: root,
            ignoredPaths: ignoredPaths,
            ignoredExtensions: ignoredExtensions,
            includeHidden: true
        )
    }
}
