# Roadmap

This is an honest account of what exists and what remains. The original brief
described a full commercial product; this repository delivers a working,
well-architected foundation with the core engine and primary workflows
complete. The items below are sequenced so each builds on the current
architecture without rework.

## Implemented (v0.1)

- Cancellable, chunked, memory-bounded recursive scanner (APFS-aware sizing).
- 18-category data-driven classification.
- Capacity dashboard with pie breakdown + ranked recommendations.
- Large File Finder (size presets + custom, multi-key sort, multi-select).
- Duplicate detection via size → head-hash → full SHA-256 funnel.
- Empty / zero-byte / broken-symlink / old-file detectors.
- Cache & developer cleanup over a 20+ location catalog (npm, yarn, pnpm, pip,
  cargo, gradle, maven, Homebrew, DerivedData, JetBrains, browsers, …).
- Search: name / extension / regex / size / date / category.
- Three-state safety engine with protected-path enforcement (fully tested).
- Cleaning engine: Move to Trash (default, reversible) + permanent delete with
  double confirmation; per-item safety re-validation; undo for trashed items.
- Report export: JSON / CSV / Markdown.
- Preferences: appearance, ignore lists, safety defaults.

## Near-term (v0.2)

- **Storage visualisation:** interactive treemap and sunburst with drill-down,
  zoom and breadcrumb navigation over the existing `FileNode` tree.
- **PDF export:** render the existing Markdown report through PDFKit.
- **Concurrent hashing:** parallelise the duplicate pipeline across cores.
- **Screenshot manager:** group by month, preview, bulk actions (the detector
  already classifies screenshots).
- **Downloads cleaner UI:** dedicated view over the existing old/large/duplicate
  download heuristics.

## Mid-term (v0.3)

- **Application manager / uninstaller:** app size incl. support files, caches,
  logs, preferences, launch agents; complete uninstall with code-sign checks.
- **Per-browser deep clean:** cookies / cache / history / local storage /
  IndexedDB / service workers, per profile, with session-loss warnings.
- **External / network / USB volume selection** in the UI (the inspector
  already enumerates them).
- **Scheduled scans & notifications.**
- **Docker integration:** images / containers / volumes via the Docker socket.

## Longer-term (v1.0)

- Historical usage graphs with a persisted local store.
- Heatmap visualisation.
- Compression / archive-in-place actions.
- Localisation (the UI is already structured for it).
- Full accessibility audit and UI test suite.
- Mac App Store sandboxed variant with security-scoped bookmarks.

## Explicitly out of scope (for safety)

- Any automatic/background deletion.
- Touching SIP-protected areas or requiring a privileged helper to modify system
  files — the app operates entirely within the user domain.
