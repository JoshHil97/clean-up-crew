import Foundation

/// Classifies a file into a `FileCategory`.
///
/// The classifier is deliberately **data-driven**: rules live in lookup tables
/// rather than a giant `switch`, so supporting a new file type is a one-line
/// change and the whole thing is trivially unit-testable. Order of evaluation
/// is significant and documented inline — the most specific signals (path
/// markers) win over the least specific (generic extensions).
public struct FileCategorizer: FileCategorizing {

    public init() {}

    public func category(for url: URL, isDirectory: Bool) -> FileCategory {
        let name = url.lastPathComponent
        let loweredName = name.lowercased()
        let ext = url.pathExtension.lowercased()
        let loweredPath = url.path.lowercased()

        // 1. Directory-name markers are the strongest signal. A folder called
        //    `node_modules` is developer junk regardless of what's inside it.
        if isDirectory {
            if let marker = Self.developerDirectoryMarkers.first(where: { loweredName == $0 }) {
                _ = marker
                return .developerArtifacts
            }
            if loweredName.hasSuffix(".app") { return .applications }
            if loweredName.hasSuffix(".photoslibrary") { return .images }
        }

        // 2. Path-based markers catch files that live *inside* well-known trees.
        if loweredPath.contains("/library/caches/") || loweredPath.contains("/caches/") {
            return .caches
        }
        if loweredPath.contains("/library/logs/") || ext == "log" {
            return .logs
        }
        if loweredPath.contains("/downloads/") {
            // Downloads are further specialised below by extension, but if we
            // can't tell, the location is still meaningful.
            if Self.archiveExtensions.contains(ext) || Self.diskImageExtensions.contains(ext) {
                // fall through to type-based rules for a more precise label
            } else if ext.isEmpty {
                return .downloads
            }
        }
        if isScreenshot(name: loweredName, path: loweredPath) {
            return .screenshots
        }

        // 3. Extension-based classification — the common case.
        if Self.diskImageExtensions.contains(ext)   { return .diskImages }
        if Self.archiveExtensions.contains(ext)     { return .archives }
        if Self.imageExtensions.contains(ext)       { return .images }
        if Self.videoExtensions.contains(ext)       { return .videos }
        if Self.audioExtensions.contains(ext)       { return .audio }
        if Self.sourceCodeExtensions.contains(ext)  { return .sourceCode }
        if Self.documentExtensions.contains(ext)    { return .documents }
        if Self.backupExtensions.contains(ext)      { return .backups }
        if Self.temporaryExtensions.contains(ext)   { return .temporary }

        // 4. Cloud-sync placeholder files (iCloud offloaded content).
        if ext == "icloud" || loweredName.hasPrefix(".") && loweredName.hasSuffix(".icloud") {
            return .cloudSync
        }

        return .other
    }

    /// Screenshots on macOS default to "Screen Shot …"/"Screenshot …" PNGs on
    /// the Desktop, but users relocate and rename them, so we also honour the
    /// `com.apple.screencapture` naming and a screenshots folder.
    private func isScreenshot(name: String, path: String) -> Bool {
        if path.contains("/screenshots/") { return true }
        let looksLikeShot = name.hasPrefix("screen shot") || name.hasPrefix("screenshot")
        return looksLikeShot && (name.hasSuffix(".png") || name.hasSuffix(".jpg"))
    }

    // MARK: - Rule tables

    static let developerDirectoryMarkers: Set<String> = [
        "node_modules", "bower_components", "build", "dist", "out", "coverage",
        "deriveddata", ".gradle", ".terraform", "target", "pods",
        ".venv", "venv", "__pycache__", ".mypy_cache", ".pytest_cache",
        ".next", ".nuxt", ".parcel-cache", ".cargo", ".stack-work"
    ]

    static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "heic", "heif", "tiff", "tif", "bmp",
        "webp", "raw", "cr2", "nef", "arw", "svg", "psd"
    ]

    static let videoExtensions: Set<String> = [
        "mov", "mp4", "m4v", "avi", "mkv", "wmv", "flv", "webm", "mpg",
        "mpeg", "3gp", "prores"
    ]

    static let audioExtensions: Set<String> = [
        "mp3", "aac", "wav", "aiff", "aif", "flac", "m4a", "ogg", "wma",
        "alac", "opus"
    ]

    static let archiveExtensions: Set<String> = [
        "zip", "rar", "7z", "tar", "gz", "bz2", "xz", "tgz", "zst", "lz",
        "cab", "war", "jar"
    ]

    static let diskImageExtensions: Set<String> = ["dmg", "iso", "img", "sparseimage", "sparsebundle"]

    static let sourceCodeExtensions: Set<String> = [
        "swift", "c", "h", "m", "mm", "cpp", "cc", "hpp", "java", "kt",
        "js", "ts", "jsx", "tsx", "py", "rb", "go", "rs", "php", "cs",
        "sh", "bash", "zsh", "sql", "html", "css", "scss", "json", "yaml",
        "yml", "toml", "xml", "gradle", "podspec"
    ]

    static let documentExtensions: Set<String> = [
        "pdf", "doc", "docx", "pages", "txt", "rtf", "md", "markdown",
        "xls", "xlsx", "numbers", "ppt", "pptx", "key", "csv", "epub"
    ]

    static let backupExtensions: Set<String> = ["bak", "backup", "old", "sparsebundle", "timemachine"]

    static let temporaryExtensions: Set<String> = ["tmp", "temp", "cache", "part", "crdownload", "download"]
}
