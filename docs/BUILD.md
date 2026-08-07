# Build & Packaging

## Prerequisites
- macOS 14+ and Xcode 15+ (Swift 5.9 toolchain).

## Everyday development

```bash
swift build            # compile everything
swift test             # run the engine unit tests
swift run StorageCleaner   # launch the app
```

Or open the package in Xcode (`File › Open…` → `Package.swift`) and use the
`StorageCleaner` run scheme. SwiftUI previews work for the individual views.

## Producing a distributable .app

`swift build` produces a plain executable, not a bundled `.app`. To ship a
proper application:

1. **Recommended — an Xcode app target.** Create a macOS App target in a
   workspace that references this package, set its Swift files to the app
   sources (or depend on `StorageCleanerCore` and add the `StorageCleanerApp`
   sources), and point the target at `AppSupport/Info.plist` and
   `AppSupport/StorageCleaner.entitlements`. This gives you signing,
   entitlements, and a bundle out of the box.

2. **Script-based bundling.** Wrap the `swift build -c release` binary in an
   `.app` layout:

   ```
   StorageCleaner.app/
     Contents/
       MacOS/StorageCleaner      # the release binary
       Info.plist                # from AppSupport/
       Resources/
   ```

   then `codesign` and `xcrun notarytool submit` for distribution.

## Signing & notarisation (outline)

```bash
codesign --deep --force --options runtime \
  --entitlements AppSupport/StorageCleaner.entitlements \
  --sign "Developer ID Application: Your Name (TEAMID)" \
  StorageCleaner.app

xcrun notarytool submit StorageCleaner.app.zip \
  --apple-id you@example.com --team-id TEAMID --wait
xcrun stapler staple StorageCleaner.app
```

## Full Disk Access

The default (non-sandboxed) build needs Full Disk Access to analyse the whole
home folder. After launching, grant it in System Settings › Privacy & Security ›
Full Disk Access. Without it the app still runs but only sees already-permitted
folders. See `docs/SECURITY.md` for the sandboxed App Store alternative.
