import Foundation
import os

/// Thin wrapper over the unified logging system (`os.Logger`).
///
/// Centralising log creation gives every subsystem a consistent subsystem/
/// category convention, makes it trivial to filter in Console.app, and keeps
/// `import os` out of the rest of the codebase. Structured logging (rather than
/// `print`) is one of the code-quality requirements.
public enum Log {

    /// Reverse-DNS subsystem shared by every category.
    public static let subsystem = "com.storagecleaner.app"

    public static let scanning   = Logger(subsystem: subsystem, category: "scanning")
    public static let cleaning   = Logger(subsystem: subsystem, category: "cleaning")
    public static let safety     = Logger(subsystem: subsystem, category: "safety")
    public static let duplicates = Logger(subsystem: subsystem, category: "duplicates")
    public static let ui         = Logger(subsystem: subsystem, category: "ui")
    public static let general    = Logger(subsystem: subsystem, category: "general")
}
