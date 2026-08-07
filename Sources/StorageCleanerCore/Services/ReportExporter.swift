import Foundation

/// Serialises a scan into a shareable report.
///
/// PDF generation belongs in the UI layer (it needs AppKit/PDFKit), so this
/// core type produces the text-based formats — JSON, CSV and Markdown — that
/// are pure `String`/`Data` transforms and fully testable. The app layer wraps
/// the Markdown output to render PDF.
public struct ReportExporter: Sendable {

    public enum Format: String, CaseIterable, Identifiable, Sendable {
        case json, csv, markdown
        public var id: String { rawValue }
        public var fileExtension: String { rawValue == "markdown" ? "md" : rawValue }
    }

    public init() {}

    /// A flat, serialisable summary derived from a scan result.
    public struct Row: Codable, Sendable {
        public let path: String
        public let sizeBytes: Int64
        public let category: String
        public let isDirectory: Bool
        public let modified: Date?
    }

    private func rows(from result: ScanResult, limit: Int) -> [Row] {
        NodeAnalysis
            .largeFiles(in: result.root, minimum: .zero)
            .prefix(limit)
            .map {
                Row(
                    path: $0.url.path,
                    sizeBytes: $0.size.bytes,
                    category: ($0.category ?? .other).displayName,
                    isDirectory: $0.isDirectory,
                    modified: $0.modifiedAt
                )
            }
    }

    public func export(_ result: ScanResult, as format: Format, topN limit: Int = 1000) throws -> Data {
        switch format {
        case .json:     return try json(result, limit: limit)
        case .csv:      return csv(result, limit: limit)
        case .markdown: return markdown(result, limit: limit)
        }
    }

    private func json(_ result: ScanResult, limit: Int) throws -> Data {
        struct Payload: Codable {
            let generatedAt: Date
            let root: String
            let totalSizeBytes: Int64
            let filesScanned: Int
            let directoriesScanned: Int
            let items: [Row]
        }
        let payload = Payload(
            generatedAt: Date(),
            root: result.root.url.path,
            totalSizeBytes: result.root.size.bytes,
            filesScanned: result.filesScanned,
            directoriesScanned: result.directoriesScanned,
            items: rows(from: result, limit: limit)
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    private func csv(_ result: ScanResult, limit: Int) -> Data {
        var lines = ["path,size_bytes,category,is_directory,modified"]
        let iso = ISO8601DateFormatter()
        for row in rows(from: result, limit: limit) {
            let modified = row.modified.map { iso.string(from: $0) } ?? ""
            // Escape any embedded quotes/commas in the path per RFC 4180.
            let escapedPath = "\"\(row.path.replacingOccurrences(of: "\"", with: "\"\""))\""
            lines.append("\(escapedPath),\(row.sizeBytes),\(row.category),\(row.isDirectory),\(modified)")
        }
        return Data(lines.joined(separator: "\n").utf8)
    }

    private func markdown(_ result: ScanResult, limit: Int) -> Data {
        var md = """
        # Storage Scan Report

        - **Root:** `\(result.root.url.path)`
        - **Total size:** \(result.root.size.formatted)
        - **Files scanned:** \(result.filesScanned)
        - **Directories scanned:** \(result.directoriesScanned)
        - **Duration:** \(String(format: "%.1f", result.duration))s

        ## Largest items

        | Size | Category | Path |
        | ---: | :------- | :--- |

        """
        for row in rows(from: result, limit: min(limit, 100)) {
            md += "| \(ByteCount(row.sizeBytes).formatted) | \(row.category) | `\(row.path)` |\n"
        }
        return Data(md.utf8)
    }
}
