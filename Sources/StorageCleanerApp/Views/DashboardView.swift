import SwiftUI
import Charts
import StorageCleanerCore

/// The Dashboard: capacity ring, category breakdown (pie + bars) and the
/// prioritised recommendations.
struct DashboardView: View {

    @ObservedObject var scanStore: ScanStore
    @StateObject private var model: DashboardViewModel

    init(scanStore: ScanStore) {
        self.scanStore = scanStore
        _model = StateObject(wrappedValue: DashboardViewModel(environment: .live))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                capacitySection
                if !model.breakdown.isEmpty {
                    breakdownSection
                    recommendationsSection
                } else {
                    ScanNeededState(isScanning: scanStore.isScanning)
                        .frame(minHeight: 240)
                }
            }
            .padding(20)
        }
        .onAppear { model.loadVolumes() }
        .onReceive(scanStore.$result.compactMap { $0 }) { result in
            model.update(from: result)
        }
    }

    // MARK: Capacity

    @ViewBuilder
    private var capacitySection: some View {
        if let volume = model.selectedVolume {
            HStack(alignment: .center, spacing: 24) {
                CapacityRing(volume: volume)
                VStack(alignment: .leading, spacing: 10) {
                    Text(volume.name).font(.title2).bold()
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        StatTile(title: "Used", value: volume.usedCapacity.formatted, systemImage: "chart.pie.fill")
                        StatTile(title: "Free", value: volume.availableCapacity.formatted, systemImage: "internaldrive")
                        StatTile(title: "Total", value: volume.totalCapacity.formatted, systemImage: "externaldrive")
                        StatTile(title: "Reclaimable", value: model.totalReclaimable.formatted, systemImage: "sparkles")
                    }
                }
                Spacer()
            }
        } else {
            ProgressView("Reading volumes…")
        }
    }

    // MARK: Breakdown

    private var breakdownSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Storage by Category").font(.headline)
            HStack(alignment: .top, spacing: 24) {
                Chart(model.breakdown) { usage in
                    SectorMark(
                        // `Double` is `Plottable`; `Int64` is not, so convert.
                        angle: .value("Size", Double(usage.size.bytes)),
                        innerRadius: .ratio(0.55),
                        angularInset: 1.5
                    )
                    .cornerRadius(3)
                    .foregroundStyle(CategoryPalette.color(for: usage.category))
                }
                .frame(width: 220, height: 220)

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(model.breakdown.prefix(10)) { usage in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(CategoryPalette.color(for: usage.category))
                                .frame(width: 10, height: 10)
                            Text(usage.category.displayName)
                            Spacer()
                            Text(usage.size.formatted)
                                .foregroundStyle(.secondary).monospacedDigit()
                        }
                        .font(.callout)
                    }
                }
                .frame(maxWidth: 320)
            }
        }
        .padding(16)
        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: Recommendations

    @ViewBuilder
    private var recommendationsSection: some View {
        if !model.recommendations.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Recommendations").font(.headline)
                ForEach(model.recommendations) { rec in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundStyle(.yellow)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rec.title).bold()
                            Text(rec.detail).font(.callout).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(rec.estimatedSavings.formatted)
                            .font(.callout).bold().monospacedDigit()
                            .foregroundStyle(.green)
                    }
                    .padding(12)
                    .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }
}
