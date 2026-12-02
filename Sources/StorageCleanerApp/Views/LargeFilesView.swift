import SwiftUI
import StorageCleanerCore

/// Large File Finder: filter by size, sort, multi-select and clean.
struct LargeFilesView: View {

    @ObservedObject var scanStore: ScanStore
    @StateObject private var model: LargeFilesViewModel
    @StateObject private var runner: PlanRunner

    init(scanStore: ScanStore) {
        self.scanStore = scanStore
        _model = StateObject(wrappedValue: LargeFilesViewModel(environment: .live))
        _runner = StateObject(wrappedValue: PlanRunner(environment: .live))
    }

    var body: some View {
        VStack(spacing: 0) {
            controlBar
            Divider()
            if model.files.isEmpty {
                ScanNeededState(isScanning: scanStore.isScanning)
            } else {
                fileTable
            }
            if !model.selection.isEmpty { actionBar }
        }
        .onReceive(scanStore.$result) { _ in model.refresh(from: scanStore.result) }
        .onChange(of: model.threshold) { model.refresh(from: scanStore.result) }
        .onChange(of: model.sortKey) { model.refresh(from: scanStore.result) }
        .cleaningConfirmation(runner)
    }

    private var controlBar: some View {
        HStack {
            Picker("Size", selection: $model.threshold) {
                ForEach(SizeThreshold.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented).fixedSize()

            Spacer()

            Picker("Sort", selection: $model.sortKey) {
                ForEach(FileSortKey.allCases) { Text($0.label).tag($0) }
            }
            .fixedSize()
        }
        .padding(12)
    }

    private var fileTable: some View {
        Table(model.files, selection: $model.selection) {
            TableColumn("Name") { node in
                HStack {
                    Image(systemName: (node.category ?? .other).symbolName)
                        .foregroundStyle(CategoryPalette.color(for: node.category ?? .other))
                    Text(node.name).lineLimit(1)
                    SafetyBadge(verdict: model.verdict(for: node))
                }
            }
            TableColumn("Size") { node in
                Text(node.size.formatted).monospacedDigit()
            }
            .width(90)
            TableColumn("Category") { node in
                Text((node.category ?? .other).displayName).foregroundStyle(.secondary)
            }
            .width(140)
            TableColumn("Location") { node in
                Text(node.url.deletingLastPathComponent().path)
                    .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    .help(node.url.path)
            }
        }
    }

    private var actionBar: some View {
        HStack {
            Text("\(model.selection.count) selected · \(model.selectedSize.formatted)")
                .foregroundStyle(.secondary)
            Spacer()
            Button("Move to Trash") {
                runner.requestConfirmation(for: model.makePlan(action: .moveToTrash))
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.selectedFiles.allSatisfy { !model.verdict(for: $0).isDeletable })
        }
        .padding(12)
        .background(.bar)
    }
}
