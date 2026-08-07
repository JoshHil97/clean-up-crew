import SwiftUI
import StorageCleanerCore

/// Search across the scanned tree by name, extension, regex, size and date.
struct SearchView: View {

    @EnvironmentObject private var environment: AppEnvironment
    @ObservedObject var scanStore: ScanStore

    @State private var nameContains = ""
    @State private var fileExtension = ""
    @State private var useRegex = false
    @State private var minSizeMB = ""
    @State private var results: [FileNode] = []

    var body: some View {
        VStack(spacing: 0) {
            queryBar
            Divider()
            if results.isEmpty {
                ContentUnavailableViewCompat(
                    title: "Search your files",
                    systemImage: "magnifyingglass",
                    description: scanStore.result == nil
                        ? "Run a scan first."
                        : "Enter a query above to filter the scanned files."
                )
            } else {
                Table(results) {
                    TableColumn("Name") { Text($0.name).lineLimit(1) }
                    TableColumn("Size") { Text($0.size.formatted).monospacedDigit() }.width(90)
                    TableColumn("Path") {
                        Text($0.url.path).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                    }
                }
            }
        }
    }

    private var queryBar: some View {
        VStack(spacing: 8) {
            HStack {
                TextField(useRegex ? "Regex pattern" : "Name contains", text: $nameContains)
                    .textFieldStyle(.roundedBorder)
                TextField("Extension", text: $fileExtension)
                    .textFieldStyle(.roundedBorder).frame(width: 120)
                TextField("Min MB", text: $minSizeMB)
                    .textFieldStyle(.roundedBorder).frame(width: 90)
                Toggle("Regex", isOn: $useRegex)
                Button("Search", action: runSearch)
                    .buttonStyle(.borderedProminent)
                    .disabled(scanStore.result == nil)
            }
            HStack {
                Text(results.isEmpty ? " " : "\(results.count) result(s)")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(12)
    }

    private func runSearch() {
        guard let root = scanStore.result?.root else { return }
        let query = SearchQuery(
            nameContains: useRegex ? nil : (nameContains.isEmpty ? nil : nameContains),
            fileExtension: fileExtension.isEmpty ? nil : fileExtension,
            regexPattern: useRegex && !nameContains.isEmpty ? nameContains : nil,
            minSize: Double(minSizeMB).map { ByteCount.megabytes($0) }
        )
        results = NodeAnalysis.sort(environment.searchEngine.search(query, in: root), by: .size)
    }
}
