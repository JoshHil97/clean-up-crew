# Security & Safety Review

A cleaner's job is to delete files, so the highest-severity risk is **deleting
the wrong thing**. This document reviews how the design mitigates that and other
risks. The safety model is the most heavily tested part of the codebase
(`SafetyEvaluatorTests`, `CleaningEngineTests`).

## Threat model

| Risk | Severity | Mitigation |
| --- | --- | --- |
| Deleting a protected OS location (`/System`, `/usr`, SIP areas) | Critical | `ProtectedPaths.blockedPrefixes` → `SafetyEvaluator` returns `.blocked`; re-checked in `CleaningEngine` |
| Deleting irreplaceable user data (Photos, Mail, Keychains, device backups) | Critical | `ProtectedPaths.irreplaceableFragments` → `.blocked` |
| Silently removing session/login data (cookies, local storage) | High | `sensitiveFragments` → `.requiresExplicitConsent`, warned in UI |
| Removing project secrets (`.env`) | High | matched as sensitive; explicit warning, never auto-selected |
| Path traversal (`..`) sneaking into a protected root | High | paths are `standardizedFileURL`-normalised before evaluation (tested) |
| Following a symlink out of the scan scope | Medium | `followSymlinks` defaults to **false** |
| Irreversible deletion by mistake | Medium | default action is **Move to Trash** (reversible); permanent delete needs a second confirmation |
| Data loss from a bug in one layer | Medium | safety enforced in 3 independent layers (view model, UI, engine) |
| Log leakage of sensitive paths | Low | `os.Logger` with `.public`/`.private` privacy annotations; file *contents* are never logged |

## The safety verdict

`SafetyEvaluator.evaluate(_:)` returns one of three states:

- `.blocked(reason:)` — never deletable. System roots and irreplaceable data.
- `.requiresExplicitConsent(reason:)` — deletable but the UI must warn loudly.
- `.allowed` — normal confirmation applies.

It is a **pure function of the path string** (no disk access), which makes it
deterministic and exhaustively testable. It **fails closed**: matches are
checked hard-blocks first, then irreplaceable, then sensitive, then allow — so a
sensitive item nested under a protected root stays blocked.

## Defence in depth

The `CleaningEngine` re-runs the safety evaluation on every item at the moment
before deletion, independently of whatever the UI did. `CleaningEngineTests`
asserts that a protected path placed directly into a plan is refused. This means
even a future UI regression cannot delete a protected path.

## Reversibility

- The default and preferred action is `moveToTrash`, implemented via
  `FileManager.trashItem(at:resultingItemURL:)`, which records the original
  location so both macOS "Put Back" and the app's own `restore(from:to:)` work.
- `deletePermanently` exists but is never the default and requires an explicit
  second confirmation in `ConfirmationSheet`.

## Cache cleaning is content-only

When cleaning a cache directory, the app removes the directory's **contents**,
not the directory itself, so applications keep functioning and simply repopulate
their cache. Active/system caches are never targeted automatically.

## Privacy & telemetry

- The app performs **no network requests** and collects **no telemetry**. All
  analysis is local.
- Logs use the unified logging system with privacy annotations; file contents
  are never read into logs, and duplicate detection hashes are computed locally
  and never transmitted.

## Distribution & entitlements

See `AppSupport/StorageCleaner.entitlements`. Two models are supported:

1. **Notarised, non-sandboxed (default):** requires user-granted Full Disk
   Access. Enables whole-home analysis, matching DaisyDisk/OmniDiskSweeper.
2. **App Store, sandboxed:** relies on user-selected folders via
   security-scoped bookmarks; functionality is limited to granted folders.

## Known limitations / residual risk

- Protected-path rules are path-based heuristics. They are conservative (prefer
  blocking) but a user with an unusual layout could have a legitimate item
  matched as sensitive — this errs toward warning, never toward silent deletion.
- The app does not currently verify code-signing of apps before offering an
  uninstall (uninstaller is on the roadmap, not yet implemented).
