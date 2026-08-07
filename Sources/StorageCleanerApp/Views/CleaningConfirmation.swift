import SwiftUI
import StorageCleanerCore

/// A view modifier that renders the confirmation sheet and the post-run report
/// for a `PlanRunner`. Attaching it to any screen gives that screen the full,
/// consistent safety-first confirmation experience for free.
struct CleaningConfirmation: ViewModifier {
    @ObservedObject var runner: PlanRunner

    func body(content: Content) -> some View {
        content
            // Driven by `isPresented` rather than `item:` — a `CleaningPlan`
            // has no stable identity, and wrapping it in a fresh-UUID box each
            // render would make `.sheet(item:)` dismiss and re-present on every
            // view update.
            .sheet(isPresented: Binding(
                get: { runner.pendingPlan != nil },
                set: { if !$0 { runner.cancel() } }
            )) {
                if let plan = runner.pendingPlan {
                    ConfirmationSheet(plan: plan, runner: runner)
                }
            }
            .sheet(isPresented: Binding(
                get: { runner.lastReport != nil },
                set: { if !$0 { runner.dismissReport() } }
            )) {
                if let report = runner.lastReport {
                    ReportSheet(report: report, runner: runner)
                }
            }
    }
}

extension View {
    func cleaningConfirmation(_ runner: PlanRunner) -> some View {
        modifier(CleaningConfirmation(runner: runner))
    }
}

/// The confirmation sheet — the single moment where the app tells the user
/// *exactly* what will happen before it happens.
private struct ConfirmationSheet: View {
    let plan: CleaningPlan
    @ObservedObject var runner: PlanRunner

    private var isPermanent: Bool {
        plan.items.contains { $0.action == .deletePermanently }
    }
    private var sensitive: [CleaningItem] { runner.sensitiveItems(in: plan) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(
                isPermanent ? "Permanently delete \(plan.items.count) item(s)?"
                            : "Move \(plan.items.count) item(s) to Trash?",
                systemImage: isPermanent ? "trash.slash" : "trash"
            )
            .font(.title3).bold()

            Text("This will free approximately \(plan.totalSize.formatted).")
                .foregroundStyle(.secondary)

            if isPermanent {
                Label("Permanent deletion cannot be undone.", systemImage: "exclamationmark.octagon.fill")
                    .foregroundStyle(.red).font(.callout)
            } else {
                Label("Items go to the Trash and can be restored.", systemImage: "arrow.uturn.backward")
                    .foregroundStyle(.secondary).font(.callout)
            }

            if !sensitive.isEmpty {
                GroupBox {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("\(sensitive.count) sensitive item(s)", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange).font(.callout).bold()
                        Text("Some items may affect logins, sessions, or personal work. Review before continuing.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

            // A scrollable, explicit list of every affected path.
            GroupBox("Items") {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(plan.items) { item in
                            HStack {
                                Text(item.url.lastPathComponent).lineLimit(1)
                                Spacer()
                                Text(item.size.formatted).foregroundStyle(.secondary).monospacedDigit()
                            }
                            .font(.caption)
                            .help(item.url.path)
                        }
                    }
                }
                .frame(maxHeight: 180)
            }

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { runner.cancel() }
                    .keyboardShortcut(.cancelAction)
                Button(isPermanent ? "Delete Permanently" : "Move to Trash", role: .destructive) {
                    Task { await runner.confirmAndRun() }
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}

/// The post-run summary with an Undo affordance for trashed items.
private struct ReportSheet: View {
    let report: CleaningReport
    @ObservedObject var runner: PlanRunner

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Reclaimed \(report.reclaimedSize.formatted)", systemImage: "checkmark.seal.fill")
                .font(.title3).bold().foregroundStyle(.green)

            Text("\(report.reclaimedCount) item(s) cleaned.")
                .foregroundStyle(.secondary)

            if !report.failures.isEmpty {
                GroupBox("Skipped / Failed (\(report.failures.count))") {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(report.failures) { outcome in
                                Text(outcome.url.lastPathComponent + statusSuffix(outcome.status))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxHeight: 120)
                }
            }

            HStack {
                Spacer()
                Button("Done") { runner.dismissReport() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 420)
    }

    private func statusSuffix(_ status: CleaningOutcome.Status) -> String {
        switch status {
        case .reclaimed: return ""
        case .blockedBySafety(let r): return " — blocked: \(r)"
        case .failed(let r): return " — failed: \(r)"
        }
    }
}
