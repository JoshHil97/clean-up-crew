# Storage Cleaner

A native macOS storage-management application — a transparent, **safety-first**
alternative to CleanMyMac / DaisyDisk / OmniDiskSweeper. It scans, analyses,
categorises and helps you reclaim disk space, and it **never deletes anything
without your explicit confirmation**.

Built with SwiftUI, Swift Concurrency and CryptoKit. 100% Swift, no storyboards,
MVVM + dependency injection, with a UI-agnostic, unit-tested engine.

> **Scope note (please read).** This repository is a genuine, working
> foundation — a buildable app with a real scanning/duplicate/cleaning engine
> and a working SwiftUI UI — not a finished commercial product. The original
> brief listed dozens of subsystems (every browser, every package manager, PDF
> export, treemaps, scheduled scans, an uninstaller, etc.). What is implemented
> today versus what is scaffolded/planned is tracked honestly in
> [`docs/ROADMAP.md`](docs/ROADMAP.md) and in the "Feature status" table below.
> The architecture is deliberately built so the remaining features slot in
> without rework.

---

## Feature status

| Area | Status | Notes |
| --- | --- | --- |
| Capacity dashboard (used/free/total, category pie + legend) | ✅ Implemented | `DashboardView`, `StorageInspector` |
| Recursive, cancellable, chunked scanner | ✅ Implemented | `FileSystemScanner` (actor) |
| Intelligent categorisation (18 categories) | ✅ Implemented | `FileCategorizer`, data-driven |
| Large File Finder (size filters, sorting, multi-select) | ✅ Implemented | `LargeFilesView` |
| Duplicate detection (size → head → full SHA-256) | ✅ Implemented | `DuplicateDetector` |
| Empty / zero-byte / broken-symlink / old-file detectors | ✅ Implemented | `NodeAnalysis` |
| Cache & developer cleanup (catalog of 20+ locations) | ✅ Implemented | `LocationCatalog`, `CleanupView` |
| Search (name / extension / regex / size / date / category) | ✅ Implemented | `SearchEngine` |
| Smart recommendations (ranked by savings) | ✅ Implemented | `RecommendationEngine` |
| Safety engine (protected paths, 3-state verdicts) | ✅ Implemented | `SafetyEvaluator` + tests |
| Cleaning engine (Trash / permanent, undo, re-checks safety) | ✅ Implemented | `CleaningEngine` (actor) |
| Report export (JSON / CSV / Markdown) | ✅ Implemented | `ReportExporter` |
| Preferences (appearance, ignore lists, safety defaults) | ✅ Implemented | `SettingsView` |
| Treemap / sunburst / heatmap visualisations | 🟡 Planned | see roadmap |
| PDF export, scheduled scans, app uninstaller, per-browser deep clean | 🟡 Planned | see roadmap |

---

## Requirements

- macOS 14 (Sonoma) or later — the UI uses Swift Charts' `SectorMark` and
  `ContentUnavailableView`. The `StorageCleanerCore` engine itself has no such
  floor and is portable further back.
- Xcode 15+ / Swift 5.9+

## Build & run

The project is a Swift Package with two targets: the reusable engine
(`StorageCleanerCore`) and the SwiftUI app (`StorageCleaner`).

```bash
# Run the unit tests (engine logic — no UI required)
swift test

# Launch the app from the command line
swift run StorageCleaner
```

Or open `Package.swift` in Xcode and run the `StorageCleaner` scheme.

For a distributable, notarised `.app` bundle (with the reference `Info.plist`
and entitlements in `AppSupport/`), see [`docs/BUILD.md`](docs/BUILD.md).

### Granting access

Because a storage cleaner reads across your home folder, on first run macOS will
prompt for folder access. For full functionality, grant **Full Disk Access** in
System Settings › Privacy & Security. The app works without it, but only sees
the folders you have already granted. See [`docs/SECURITY.md`](docs/SECURITY.md)
for the sandboxing trade-offs.

## Project layout

```
Sources/
  StorageCleanerCore/     # UI-agnostic engine (this is the heart of the app)
    Models/               # ByteCount, FileNode, FileCategory, overviews…
    Scanning/             # FileSystemScanner, StorageInspector, NodeAnalysis
    Categorization/       # FileCategorizer
    Duplicates/           # DuplicateDetector (SHA-256 pipeline), DuplicateGroup
    Safety/               # ProtectedPaths, SafetyEvaluator, SafetyVerdict
    Cleaning/             # CleaningEngine, CleaningPlan, LocationCatalog
    Services/             # RecommendationEngine, SearchEngine, ReportExporter
    Protocols/            # Service protocols (the DI seams)
    Utilities/            # Logging, size thresholds
  StorageCleanerApp/      # SwiftUI application (MVVM)
    App/                  # @main entry, DI container, preferences
    ViewModels/           # One ObservableObject per screen + shared ScanStore
    Views/                # Dashboard, LargeFiles, Duplicates, Cleanup, Search…
Tests/
  StorageCleanerCoreTests/  # XCTest suites for the engine
docs/                     # Architecture, Security, Performance, Roadmap, Build
AppSupport/               # Reference Info.plist + entitlements for packaging
```

## Documentation

- [Architecture](docs/ARCHITECTURE.md) — how the subsystems fit together
- [Security review](docs/SECURITY.md) — the safety model, threat analysis
- [Performance](docs/PERFORMANCE.md) — scanning/hashing strategy and costs
- [Roadmap](docs/ROADMAP.md) — what's next, honestly scoped
- [Build & packaging](docs/BUILD.md)

## Design principles

1. **Safety over aggression.** Nothing is deleted automatically. Every removal
   is confirmed, shows exactly what will happen, and prefers the (reversible)
   Trash. Protected system and irreplaceable-data paths can never be selected.
2. **The UI is a thin shell.** All real logic lives in a testable engine behind
   protocols. View models orchestrate; they don't implement.
3. **Honesty.** Progress bars reflect real work; sizes match Finder; the roadmap
   states plainly what is and isn't built.

## License

MIT — see [`LICENSE`](LICENSE).
