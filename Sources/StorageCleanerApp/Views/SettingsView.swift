import SwiftUI
import StorageCleanerCore

/// The Preferences window (⌘,). Appearance, safety defaults and ignore lists.
struct SettingsView: View {

    @EnvironmentObject private var preferences: PreferencesStore

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }
            safetyTab
                .tabItem { Label("Safety", systemImage: "lock.shield") }
            ignoreTab
                .tabItem { Label("Ignore Lists", systemImage: "nosign") }
        }
        .frame(width: 480, height: 360)
        .padding()
    }

    private var generalTab: some View {
        Form {
            Picker("Appearance", selection: Binding(
                get: { preferences.appearance },
                set: { preferences.appearance = $0 }
            )) {
                ForEach(PreferencesStore.Appearance.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
        }
        .padding()
    }

    private var safetyTab: some View {
        Form {
            Toggle("Prefer moving to Trash over deleting", isOn: $preferences.defaultToTrash)
            Toggle("Always confirm permanent deletion", isOn: $preferences.confirmPermanentDelete)
            Text("Protected system locations (e.g. /System, /usr, Photos Library, Keychains) can never be removed regardless of these settings.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding()
    }

    private var ignoreTab: some View {
        Form {
            Section("Ignored Extensions (comma separated)") {
                TextField("e.g. sketch, psd", text: Binding(
                    get: { preferences.ignoredExtensionsText },
                    set: { preferences.ignoredExtensionsText = $0 }
                ))
            }
            Section("Ignored Paths (one per line)") {
                TextEditor(text: Binding(
                    get: { preferences.ignoredPathsText },
                    set: { preferences.ignoredPathsText = $0 }
                ))
                .frame(height: 120)
                .font(.system(.body, design: .monospaced))
            }
        }
        .padding()
    }
}
