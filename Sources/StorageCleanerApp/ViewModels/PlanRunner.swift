import Foundation
import Combine
import StorageCleanerCore

/// Coordinates the confirm → execute → report flow for a `CleaningPlan`.
///
/// Centralising this guarantees every screen deletes through the *same*
/// confirmed path — nothing in the app can remove files without going through a
/// `PlanRunner`, which itself defers to the `CleaningEngine` (which re-checks
/// safety). It also owns the "last report" so the UI can show an Undo banner.
@MainActor
public final class PlanRunner: ObservableObject {

    /// The plan awaiting confirmation, if any. Non-nil drives a confirmation
    /// sheet in the UI.
    @Published public var pendingPlan: CleaningPlan?
    @Published public private(set) var lastReport: CleaningReport?
    @Published public private(set) var isRunning = false

    private let environment: AppEnvironment

    public init(environment: AppEnvironment) {
        self.environment = environment
    }

    /// Stages a plan for confirmation. Does NOT delete anything.
    public func requestConfirmation(for plan: CleaningPlan) {
        guard !plan.isEmpty else { return }
        pendingPlan = plan
    }

    /// Executes the currently pending plan after the user confirms.
    public func confirmAndRun() async {
        guard let plan = pendingPlan else { return }
        pendingPlan = nil
        isRunning = true
        defer { isRunning = false }
        lastReport = await environment.cleaningEngine.perform(plan)
    }

    public func cancel() {
        pendingPlan = nil
    }

    public func dismissReport() {
        lastReport = nil
    }

    /// Whether the pending plan touches anything needing an extra warning.
    public func sensitiveItems(in plan: CleaningPlan) -> [CleaningItem] {
        plan.items.filter { environment.safety.evaluate($0.url).needsExplicitConsent }
    }
}
