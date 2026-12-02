import SwiftUI
import StorageCleanerCore

/// Duplicate finder: SHA-256 groups, keep-strategy selection and cleanup.
struct DuplicatesView: View {

    @ObservedObject var scanStore: ScanStore
    @StateObject private var model: DuplicatesViewModel
    @StateObject private var runner: PlanRunner

    init(scanStore: ScanStore) {
        self.scanStore = scanStore
        _model = StateObject(wrappedValue: DuplicatesViewModel(environment: .live))
        _runner = StateObject(wrappedValue: PlanRunner(environment: .live))
    }

    var body: some View {
        VStack(spacing: 0) {
            controlBar
            Divider()
            content
            if !model.groups.isEmpty { actionBar }
        }
        .cleaningConfirmation(runner)
    }

    private var controlBar: some View {
        HStack {
            Picker("Keep", selection: $model.keepStrategy) {
                ForEach(DuplicateKeepStrategy.allCases) { Text($0.label).tag($0) }
            }
            .fixedSize()

            Button {
                model.detect(from: scanStore.result)
            } label: {
                Label("Find Duplicates", systemImage: "doc.on.doc")
            }
            .disabled(scanStore.result == nil || model.isRunning)

            if model.isRunning {
                ProgressView(value: model.progress).frame(width: 120)
                Button("Cancel") { model.cancel() }
            }
            Spacer()
        }
        .padding(12)
    }

    @ViewBuilder
    private var content: some View {
        if model.groups.isEmpty {
            if model.isRunning {
                ScanNeededState(isScanning: true)
            } else {
                ContentUnavailableViewCompat(
                    title: "No duplicates found",
                    systemImage: "checkmark.circle",
                    description: scanStore.result == nil
                        ? "Run a scan first, then find duplicates."
                        : "Press “Find Duplicates” to hash files and compare them."
                )
            }
        } else {
            List {
                ForEach(model.groups) { group in
                    Section {
                        ForEach(group.files) { file in
                            HStack {
                                Image(systemName: keptFile(in: group) == file ? "star.fill" : "doc")
                                    .foregroundStyle(keptFile(in: group) == file ? .yellow : .secondary)
                                VStack(alignment: .leading) {
                                    Text(file.name).lineLimit(1)
                                    Text(file.url.path)
                                        .font(.caption).foregroundStyle(.secondary)
                                        .lineLimit(1).truncationMode(.middle)
                                }
                                Spacer()
                                Text(file.size.formatted).monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                    } header: {
                        Text("\(group.files.count) copies · reclaim \(group.reclaimableSize.formatted)")
                    }
                }
            }
        }
    }

    private func keptFile(in group: DuplicateGroup) -> FileNode? {
        switch model.keepStrategy {
        case .keepNewest: return group.newest
        case .keepOldest, .keepOriginal: return group.oldest
        }
    }

    private var actionBar: some View {
        HStack {
            Text("Reclaimable: \(model.totalReclaimable.formatted)").foregroundStyle(.secondary)
            Spacer()
            Button("Move Duplicates to Trash") {
                runner.requestConfirmation(for: model.makePlan(action: .moveToTrash))
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(12)
        .background(.bar)
    }
}
