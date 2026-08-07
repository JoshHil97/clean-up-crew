import SwiftUI
import StorageCleanerCore

/// The top-level shell: a native macOS sidebar (`NavigationSplitView`) with the
/// feature sections, plus the shared scan lifecycle that every screen reads
/// from.
struct RootView: View {

    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var preferences: PreferencesStore

    @StateObject private var scanStore: ScanStore
    @State private var selection: Section? = .dashboard

    init() {
        // `@StateObject` initialisers can't read the SwiftUI environment, so the
        // store is built against `AppEnvironment.live`. That is the *same*
        // singleton injected at the app root (`StorageCleanerApp` uses
        // `AppEnvironment.live` too), so there is one shared service graph.
        _scanStore = StateObject(wrappedValue: ScanStore(environment: .live))
    }

    enum Section: String, CaseIterable, Identifiable {
        case dashboard, largeFiles, duplicates, cleanup, search
        var id: String { rawValue }

        var title: String {
            switch self {
            case .dashboard:  return "Dashboard"
            case .largeFiles: return "Large Files"
            case .duplicates: return "Duplicates"
            case .cleanup:    return "Caches & Developer"
            case .search:     return "Search"
            }
        }
        var symbol: String {
            switch self {
            case .dashboard:  return "gauge.medium"
            case .largeFiles: return "doc.viewfinder"
            case .duplicates: return "doc.on.doc"
            case .cleanup:    return "sparkles"
            case .search:     return "magnifyingglass"
            }
        }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(Section.allCases) { section in
                    Label(section.title, systemImage: section.symbol)
                        .tag(section)
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
            .safeAreaInset(edge: .bottom) { scanFooter }
        } detail: {
            detail
                .navigationTitle((selection ?? .dashboard).title)
                .toolbar { toolbarContent }
        }
        .onAppear(perform: startInitialScan)
        .onReceive(NotificationCenter.default.publisher(for: .rescanRequested)) { _ in
            rescan()
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch selection ?? .dashboard {
        case .dashboard:  DashboardView(scanStore: scanStore)
        case .largeFiles: LargeFilesView(scanStore: scanStore)
        case .duplicates: DuplicatesView(scanStore: scanStore)
        case .cleanup:    CleanupView()
        case .search:     SearchView(scanStore: scanStore)
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button(action: rescan) {
                Label("Rescan", systemImage: "arrow.clockwise")
            }
            .disabled(scanStore.isScanning)
            .help("Rescan your home folder")
        }
    }

    @ViewBuilder
    private var scanFooter: some View {
        VStack(alignment: .leading, spacing: 4) {
            Divider()
            switch scanStore.state {
            case .idle:
                Label("Ready", systemImage: "circle")
                    .foregroundStyle(.secondary)
            case .scanning(let progress):
                VStack(alignment: .leading, spacing: 2) {
                    ProgressView().controlSize(.small)
                    Text("\(progress.filesScanned) files · \(progress.bytesAccumulated.formatted)")
                        .font(.caption).foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle)
                }
            case .completed(let count, let total):
                Label("\(count) files · \(total.formatted)", systemImage: "checkmark.circle")
                    .font(.caption).foregroundStyle(.secondary)
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.red).lineLimit(2)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func startInitialScan() {
        if case .idle = scanStore.state { rescan() }
    }

    private func rescan() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        scanStore.scan(root: home, configuration: preferences.scanConfiguration(for: home))
    }
}
