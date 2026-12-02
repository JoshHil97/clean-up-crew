import SwiftUI
import StorageCleanerCore

/// Application entry point.
///
/// A pure-SwiftUI lifecycle (`App` / `WindowGroup`) — no AppDelegate, no
/// storyboard, as required. The DI container is created once and injected into
/// the environment so every screen resolves its services from the same root.
@main
struct StorageCleanerApp: App {

    @StateObject private var environment = AppEnvironment.live
    @StateObject private var preferences = PreferencesStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(environment)
                .environmentObject(preferences)
                .frame(minWidth: 960, minHeight: 640)
                .preferredColorScheme(preferences.appearance.colorScheme)
        }
        .windowStyle(.automatic)
        .commands {
            // Native menu commands / keyboard shortcuts.
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Scan") {
                Button("Rescan Home Folder") {
                    NotificationCenter.default.post(name: .rescanRequested, object: nil)
                }
                .keyboardShortcut("r", modifiers: .command)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(preferences)
        }
    }
}

extension Notification.Name {
    /// Broadcast when the user asks for a rescan via menu/shortcut.
    static let rescanRequested = Notification.Name("com.storagecleaner.rescanRequested")
}
