# Architecture

Storage Cleaner is split into two layers with a hard boundary between them:

```
┌─────────────────────────────────────────────┐
│  StorageCleanerApp  (SwiftUI, MVVM)          │
│  Views ── ViewModels ── AppEnvironment (DI)  │
└───────────────────────┬─────────────────────┘
                        │  depends only on protocols
┌───────────────────────▼─────────────────────┐
│  StorageCleanerCore  (pure engine)           │
│  Scanner · Categorizer · Duplicates ·        │
│  Safety · Cleaning · Recommendations ·       │
│  Search · Export                             │
└─────────────────────────────────────────────┘
```

The app target may import the core; the core **never** imports the app or any UI
framework. This is what makes the engine unit-testable in isolation and keeps
business rules out of views.

## Patterns

### MVVM
Each screen has one `ObservableObject` view model (`DashboardViewModel`,
`LargeFilesViewModel`, `DuplicatesViewModel`, `CleanupViewModel`) plus the
shared `ScanStore`. Views are declarative and stateless beyond local `@State`;
view models own the async work and publish results.

### Dependency injection / composition root
`AppEnvironment` is the single composition root. It constructs the concrete
services and exposes them **only through protocols** (`FileSystemScanning`,
`SafetyEvaluating`, `CleaningExecuting`, …). View models receive an environment
and never `new` up a service themselves. Tests build an environment from fakes.

### Repository / service separation
- **Scanning** (`FileSystemScanner`) produces a `FileNode` tree — the single
  shared data structure every feature reads.
- **Analysis** services (`NodeAnalysis`, `SearchEngine`, `DuplicateDetector`,
  `RecommendationEngine`) are pure transforms *over* that tree. They add no
  state and can be tested with a hand-built tree.
- **Mutation** (`CleaningEngine`) is the only component that changes the disk,
  and it re-validates safety on every item.

### Concurrency model
- `FileSystemScanner` and `CleaningEngine` are **actors**, isolating their
  mutable state. Heavy work stays off the main actor.
- View models and `ScanStore` are `@MainActor`; only immutable snapshots
  (`ScanProgress`, `ScanResult`) cross back to the main actor for display.
- Cancellation is cooperative via `Task.checkCancellation()`, polled on a tunable
  batch cadence so Cancel is responsive without syscall overhead per file.

## The core data structure: `FileNode`

A scan yields a tree of `FileNode`s. It is a reference type because the tree is
large, shared across view models, and sizes roll up in place. Each node carries
its size, counts, timestamps and assigned `FileCategory`. Every feature is a
query or mutation over this tree:

| Feature | How it uses the tree |
| --- | --- |
| Dashboard breakdown | fold leaves into `FileCategory` buckets |
| Large File Finder | `flattened()` → filter by size → sort |
| Duplicates | `flattened()` → `DuplicateDetector` |
| Search | `flattened()` → predicate AND-chain |
| Recommendations | rule set over `flattened()` |

## Data flow for a clean (the safety-critical path)

```
User selects items in a view
        │
        ▼
ViewModel.makePlan(action:)         ← filters out anything SafetyEvaluator blocks
        │  CleaningPlan
        ▼
PlanRunner.requestConfirmation      ← stages plan; DELETES NOTHING
        │
        ▼
ConfirmationSheet                   ← shows every path, size, warnings, reversibility
        │  user confirms
        ▼
CleaningEngine.perform              ← RE-CHECKS SafetyEvaluator per item (defence in depth)
        │  CleaningReport
        ▼
ReportSheet                         ← reclaimed total + undo for trashed items
```

Safety is enforced in **three** independent places: the view model when building
the plan, the confirmation UI when presenting it, and the engine immediately
before touching each file. A bug in any one layer cannot cause a protected path
to be deleted.

## Extensibility

- **New file category:** add a case to `FileCategory` and a rule row to
  `FileCategorizer` — no other code changes.
- **New reclaimable location:** add one `ReclaimableLocation` to
  `LocationCatalog.caches`. It automatically appears, sized, in the cleanup UI.
- **New recommendation:** add one private rule method to `RecommendationEngine`.
- **Alternate back-end** (e.g. a privileged XPC helper for system areas):
  implement the existing protocols and swap them in `AppEnvironment`.
