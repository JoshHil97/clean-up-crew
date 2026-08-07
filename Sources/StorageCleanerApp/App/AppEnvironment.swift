import Foundation
import Combine
import StorageCleanerCore

/// The composition root — the single place where concrete implementations are
/// wired to the protocol abstractions the rest of the app depends on.
///
/// This is our Dependency Injection container. View models receive an
/// `AppEnvironment` and pull the services they need from it, so:
///   * no view model ever constructs a concrete service itself, and
///   * tests (or SwiftUI previews) can build an environment backed by fakes.
///
/// It is a `final class` so a single instance can be shared via the SwiftUI
/// environment; it is immutable after construction so it's safe to share.
public final class AppEnvironment: ObservableObject {

    public let scanner: FileSystemScanning
    public let inspector: StorageInspecting
    public let categorizer: FileCategorizing
    public let safety: SafetyEvaluating
    public let duplicateDetector: DuplicateDetecting
    public let cleaningEngine: CleaningExecuting
    public let recommendations: RecommendationProducing
    public let searchEngine: SearchEngine
    public let exporter: ReportExporter

    public init(
        scanner: FileSystemScanning? = nil,
        inspector: StorageInspecting? = nil,
        categorizer: FileCategorizing = FileCategorizer(),
        safety: SafetyEvaluating = SafetyEvaluator(),
        duplicateDetector: DuplicateDetecting = DuplicateDetector(),
        cleaningEngine: CleaningExecuting? = nil,
        recommendations: RecommendationProducing? = nil,
        searchEngine: SearchEngine = SearchEngine(),
        exporter: ReportExporter = ReportExporter()
    ) {
        let concreteScanner = scanner ?? FileSystemScanner(categorizer: categorizer)
        self.scanner = concreteScanner
        self.inspector = inspector ?? StorageInspector(scanner: concreteScanner)
        self.categorizer = categorizer
        self.safety = safety
        self.duplicateDetector = duplicateDetector
        self.cleaningEngine = cleaningEngine ?? CleaningEngine(safety: safety)
        self.recommendations = recommendations ?? RecommendationEngine(safety: safety)
        self.searchEngine = searchEngine
        self.exporter = exporter
    }

    /// The default production environment.
    public static let live = AppEnvironment()
}
