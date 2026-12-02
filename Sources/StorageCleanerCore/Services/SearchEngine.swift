import Foundation

/// A composable query over a scanned tree.
///
/// Each field is optional; a `nil` field means "don't filter on this". The
/// engine ANDs all supplied predicates together, so callers build up exactly
/// the query they want without a combinatorial explosion of methods.
public struct SearchQuery: Sendable {
    public var nameContains: String?
    public var fileExtension: String?
    public var regexPattern: String?
    public var minSize: ByteCount?
    public var maxSize: ByteCount?
    public var modifiedAfter: Date?
    public var modifiedBefore: Date?
    public var category: FileCategory?
    public var includeDirectories: Bool

    public init(
        nameContains: String? = nil,
        fileExtension: String? = nil,
        regexPattern: String? = nil,
        minSize: ByteCount? = nil,
        maxSize: ByteCount? = nil,
        modifiedAfter: Date? = nil,
        modifiedBefore: Date? = nil,
        category: FileCategory? = nil,
        includeDirectories: Bool = false
    ) {
        self.nameContains = nameContains
        self.fileExtension = fileExtension
        self.regexPattern = regexPattern
        self.minSize = minSize
        self.maxSize = maxSize
        self.modifiedAfter = modifiedAfter
        self.modifiedBefore = modifiedBefore
        self.category = category
        self.includeDirectories = includeDirectories
    }
}

/// Evaluates `SearchQuery`s against a scanned tree.
public struct SearchEngine: Sendable {

    public init() {}

    public func search(_ query: SearchQuery, in root: FileNode) -> [FileNode] {
        // Compile the regex once, up front, rather than per-node.
        let regex: NSRegularExpression? = query.regexPattern.flatMap {
            try? NSRegularExpression(pattern: $0, options: [.caseInsensitive])
        }

        return root.flattened().filter { node in
            if !query.includeDirectories && node.isDirectory { return false }

            if let needle = query.nameContains, !needle.isEmpty,
               !node.name.localizedCaseInsensitiveContains(needle) {
                return false
            }
            if let ext = query.fileExtension, !ext.isEmpty,
               node.url.pathExtension.lowercased() != ext.lowercased() {
                return false
            }
            if let regex {
                let range = NSRange(node.name.startIndex..., in: node.name)
                if regex.firstMatch(in: node.name, options: [], range: range) == nil { return false }
            }
            if let minSize = query.minSize, node.size < minSize { return false }
            if let maxSize = query.maxSize, node.size > maxSize { return false }
            if let after = query.modifiedAfter, let m = node.modifiedAt, m < after { return false }
            if let before = query.modifiedBefore, let m = node.modifiedAt, m > before { return false }
            if let category = query.category, node.category != category { return false }
            return true
        }
    }
}
