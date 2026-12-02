import SwiftUI
import StorageCleanerCore

/// Reusable, self-contained UI pieces shared across screens. Keeping them in one
/// place keeps the feature views focused and the visual language consistent.

/// A colour palette mapping each `FileCategory` to a stable, theme-aware hue so
/// the pie chart, bars and legends all agree.
enum CategoryPalette {
    static func color(for category: FileCategory) -> Color {
        switch category {
        case .applications:       return .blue
        case .documents:          return .indigo
        case .images:             return .pink
        case .videos:             return .purple
        case .audio:              return .teal
        case .archives:           return .brown
        case .diskImages:         return .cyan
        case .sourceCode:         return .green
        case .developerArtifacts: return .orange
        case .caches:             return .yellow
        case .logs:               return .gray
        case .temporary:          return .mint
        case .screenshots:        return .red
        case .downloads:          return .blue.opacity(0.6)
        case .cloudSync:          return .cyan.opacity(0.7)
        case .backups:            return .brown.opacity(0.7)
        case .system:             return .secondary
        case .other:              return .gray.opacity(0.5)
        }
    }
}

/// A ring gauge showing used vs. free capacity for a volume.
struct CapacityRing: View {
    let volume: VolumeInfo

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.15), lineWidth: 18)
            Circle()
                .trim(from: 0, to: volume.usedFraction)
                .stroke(
                    AngularGradient(colors: [.blue, .purple], center: .center),
                    style: StrokeStyle(lineWidth: 18, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.6), value: volume.usedFraction)
            VStack(spacing: 2) {
                Text(volume.availableCapacity.formatted)
                    .font(.title2).bold().monospacedDigit()
                Text("free of \(volume.totalCapacity.formatted)")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(width: 160, height: 160)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(Int(volume.usedFraction * 100)) percent used. \(volume.availableCapacity.formatted) free of \(volume.totalCapacity.formatted).")
    }
}

/// A compact badge reflecting a `SafetyVerdict`.
struct SafetyBadge: View {
    let verdict: SafetyVerdict

    var body: some View {
        switch verdict {
        case .allowed:
            EmptyView()
        case .requiresExplicitConsent:
            Label("Review", systemImage: "exclamationmark.triangle.fill")
                .font(.caption2).foregroundStyle(.orange)
                .help(reasonText)
        case .blocked:
            Label("Protected", systemImage: "lock.fill")
                .font(.caption2).foregroundStyle(.secondary)
                .help(reasonText)
        }
    }

    private var reasonText: String {
        switch verdict {
        case .allowed: return ""
        case .requiresExplicitConsent(let r), .blocked(let r): return r
        }
    }
}

/// A single stat tile for the dashboard header.
struct StatTile: View {
    let title: String
    let value: String
    var systemImage: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage).foregroundStyle(.secondary) }
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            Text(value).font(.title3).bold().monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// An empty-state prompt shown before a scan produces data.
struct ScanNeededState: View {
    let isScanning: Bool
    var body: some View {
        ContentUnavailableViewCompat(
            title: isScanning ? "Scanning…" : "No scan yet",
            systemImage: isScanning ? "hourglass" : "externaldrive",
            description: isScanning
                ? "Analysing your files. This can take a moment on large disks."
                : "Run a scan to analyse your storage."
        )
    }
}

/// A small empty-state view. Kept as a project-owned component (rather than the
/// system `ContentUnavailableView`) so its styling stays consistent across
/// screens and the app can back-deploy the engine UI if the floor is lowered.
struct ContentUnavailableViewCompat: View {
    let title: String
    let systemImage: String
    let description: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 40)).foregroundStyle(.secondary)
            Text(title).font(.title3).bold()
            Text(description)
                .font(.callout).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: 360)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
