import SwiftUI
import StorageCleanerCore

/// Caches & Developer cleanup: sizes the known-location catalog and offers safe
/// removal of the *contents* of selected caches.
struct CleanupView: View {

    @StateObject private var model: CleanupViewModel
    @StateObject private var runner: PlanRunner

    init() {
        _model = StateObject(wrappedValue: CleanupViewModel(environment: .live))
        _runner = StateObject(wrappedValue: PlanRunner(environment: .live))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
            if !model.selection.isEmpty { actionBar }
        }
        .task { if model.measured.isEmpty { await model.measure() } }
        .cleaningConfirmation(runner)
    }

    private var header: some View {
        HStack {
            Button {
                Task { await model.measure() }
            } label: {
                Label("Rescan Caches", systemImage: "arrow.clockwise")
            }
            .disabled(model.isMeasuring)
            if model.isMeasuring { ProgressView().controlSize(.small) }
            Spacer()
            Text("Only the contents you select are removed — apps rebuild caches automatically.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(12)
    }

    @ViewBuilder
    private var content: some View {
        if model.measured.isEmpty {
            if model.isMeasuring {
                ScanNeededState(isScanning: true)
            } else {
                ContentUnavailableViewCompat(
                    title: "Nothing to clean",
                    systemImage: "sparkles",
                    description: "No sizeable caches were found in the known locations."
                )
            }
        } else {
            List {
                ForEach(groupedByKind, id: \.0) { kind, items in
                    Section(kind.displayName) {
                        ForEach(items) { measured in
                            row(measured)
                        }
                    }
                }
            }
        }
    }

    private func row(_ measured: CleanupViewModel.MeasuredLocation) -> some View {
        HStack {
            Toggle("", isOn: Binding(
                get: { model.selection.contains(measured.id) },
                set: { _ in model.toggle(measured.id) }
            ))
            .labelsHidden()
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(measured.location.name)
                    if measured.location.affectsSessions {
                        Label("Affects sessions", systemImage: "exclamationmark.triangle.fill")
                            .labelStyle(.iconOnly).foregroundStyle(.orange)
                            .help("Removing this may sign you out.")
                    }
                }
                Text(measured.location.explanation)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Text(measured.size.formatted).monospacedDigit().foregroundStyle(.secondary)
        }
        .help(measured.url.path)
    }

    private var groupedByKind: [(ReclaimableLocation.Kind, [CleanupViewModel.MeasuredLocation])] {
        Dictionary(grouping: model.measured, by: { $0.location.kind })
            .sorted { $0.value.reduce(ByteCount.zero) { $0 + $1.size } > $1.value.reduce(ByteCount.zero) { $0 + $1.size } }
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
        }
        .padding(12)
        .background(.bar)
    }
}
