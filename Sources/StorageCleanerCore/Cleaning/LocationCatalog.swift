import Foundation

/// The catalog of known reclaimable locations the Cache and Developer cleaners
/// scan. Everything here is *user-domain* and safe to enumerate; the actual
/// decision to delete is still gated by `SafetyEvaluator` and explicit user
/// confirmation. No active/running cache is ever removed automatically — the
/// UI only ever offers what the user selects.
public enum LocationCatalog {

    // MARK: Caches (user, browser, developer, package managers)

    public static let caches: [ReclaimableLocation] = [
        // — User & app caches —
        .init(id: "user-caches", name: "User Caches", kind: .userCache,
              relativePath: "Library/Caches",
              explanation: "General per-application cache directory. Apps rebuild these on next launch."),

        // — Browser caches (cache only; cookies/logins handled separately) —
        .init(id: "safari-cache", name: "Safari Cache", kind: .browserCache,
              relativePath: "Library/Caches/com.apple.Safari",
              explanation: "Cached web content for Safari. Safe to clear; pages reload from the network."),
        .init(id: "chrome-cache", name: "Chrome Cache", kind: .browserCache,
              relativePath: "Library/Caches/Google/Chrome",
              explanation: "Cached web content for Google Chrome."),
        .init(id: "firefox-cache", name: "Firefox Cache", kind: .browserCache,
              relativePath: "Library/Caches/Firefox",
              explanation: "Cached web content for Firefox."),
        .init(id: "edge-cache", name: "Edge Cache", kind: .browserCache,
              relativePath: "Library/Caches/Microsoft Edge",
              explanation: "Cached web content for Microsoft Edge."),

        // — App caches —
        .init(id: "slack-cache", name: "Slack Cache", kind: .userCache,
              relativePath: "Library/Application Support/Slack/Cache",
              explanation: "Slack's on-disk cache of images and files."),
        .init(id: "spotify-cache", name: "Spotify Cache", kind: .userCache,
              relativePath: "Library/Caches/com.spotify.client",
              explanation: "Cached audio and images for Spotify."),

        // — Developer caches —
        .init(id: "xcode-deriveddata", name: "Xcode DerivedData", kind: .developerCache,
              relativePath: "Library/Developer/Xcode/DerivedData",
              explanation: "Build intermediates and indexes. Xcode regenerates them on the next build."),
        .init(id: "xcode-archives", name: "Xcode Archives", kind: .developerArtifact,
              relativePath: "Library/Developer/Xcode/Archives",
              explanation: "Archived app builds. Remove only ones you no longer need to distribute."),
        .init(id: "coresimulator-caches", name: "Simulator Caches", kind: .developerCache,
              relativePath: "Library/Developer/CoreSimulator/Caches",
              explanation: "Cached simulator runtimes and images."),
        .init(id: "jetbrains-cache", name: "JetBrains Caches", kind: .developerCache,
              relativePath: "Library/Caches/JetBrains",
              explanation: "IDE caches for IntelliJ, PyCharm, etc."),

        // — Package-manager caches —
        .init(id: "npm-cache", name: "npm Cache", kind: .packageManagerCache,
              relativePath: ".npm/_cacache",
              explanation: "npm's package cache. Re-downloaded on demand."),
        .init(id: "yarn-cache", name: "Yarn Cache", kind: .packageManagerCache,
              relativePath: "Library/Caches/Yarn",
              explanation: "Yarn's global package cache."),
        .init(id: "pnpm-cache", name: "pnpm Store", kind: .packageManagerCache,
              relativePath: "Library/pnpm/store",
              explanation: "pnpm's content-addressable store."),
        .init(id: "pip-cache", name: "pip Cache", kind: .packageManagerCache,
              relativePath: "Library/Caches/pip",
              explanation: "pip's wheel/download cache."),
        .init(id: "cargo-cache", name: "Cargo Registry Cache", kind: .packageManagerCache,
              relativePath: ".cargo/registry/cache",
              explanation: "Rust Cargo downloaded crate archives."),
        .init(id: "gradle-cache", name: "Gradle Cache", kind: .packageManagerCache,
              relativePath: ".gradle/caches",
              explanation: "Gradle build and dependency cache."),
        .init(id: "maven-cache", name: "Maven Repository", kind: .packageManagerCache,
              relativePath: ".m2/repository",
              explanation: "Local Maven artifact repository."),
        .init(id: "homebrew-cache", name: "Homebrew Cache", kind: .packageManagerCache,
              relativePath: "Library/Caches/Homebrew",
              explanation: "Downloaded Homebrew bottles and sources."),

        // — Logs —
        .init(id: "user-logs", name: "User Logs", kind: .logs,
              relativePath: "Library/Logs",
              explanation: "Diagnostic logs written by applications."),
    ]

    // MARK: Developer artifact directory names

    /// Directory names that, wherever they appear in a project tree, are
    /// regenerable build output. The Developer Cleanup scans a chosen root for
    /// these. `.env` is deliberately excluded — it holds secrets and is handled
    /// with an explicit warning elsewhere.
    public static let developerArtifactDirectories: Set<String> = [
        "node_modules", "build", "dist", "out", "coverage",
        ".terraform", "Pods", "DerivedData", ".gradle", "target",
        ".next", ".nuxt", ".parcel-cache", "__pycache__",
        ".pytest_cache", ".mypy_cache"
    ]

    /// Files/dirs that look reclaimable but must never be deleted without a
    /// loud warning because they hold secrets or local configuration.
    public static let developerSensitiveNames: Set<String> = [
        ".env", ".env.local", ".env.production", "venv", ".venv"
    ]
}
