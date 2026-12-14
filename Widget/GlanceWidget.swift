import SwiftUI
import WidgetKit

struct GlanceEntry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot?
}

struct GlanceProvider: TimelineProvider {
    func placeholder(in context: Context) -> GlanceEntry {
        GlanceEntry(date: .now, snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (GlanceEntry) -> Void) {
        completion(GlanceEntry(date: .now, snapshot: context.isPreview ? .sample : SnapshotStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlanceEntry>) -> Void) {
        // The app pushes reloads when data changes; this is only a fallback.
        let entry = GlanceEntry(date: .now, snapshot: SnapshotStore.load())
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(15 * 60))))
    }
}

struct GlanceWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: GlanceEntry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot, !snapshot.systems.isEmpty {
                switch family {
                case .systemSmall:
                    FleetVerdict(snapshot: snapshot, vertical: true)
                case .systemMedium:
                    HStack(alignment: .top, spacing: 10) {
                        FleetVerdict(snapshot: snapshot, vertical: true).frame(width: 128)
                        CompactList(systems: Array(snapshot.sortedSystems.prefix(3)))
                    }
                default:
                    VStack(alignment: .leading, spacing: 4) {
                        FleetVerdict(snapshot: snapshot)
                        SystemSectionList(systems: Array(snapshot.sortedSystems.prefix(4)), compact: true)
                        Spacer(minLength: 0)
                    }
                }
            } else {
                VStack(spacing: 4) {
                    Image(systemName: "server.rack").font(.title2)
                    Text(entry.snapshot?.error ?? "Open Beszel Glance to connect.")
                        .font(.caption).multilineTextAlignment(.center).foregroundStyle(.secondary)
                }
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

/// Medium widget: each system's name over one line of stat pills.
private struct CompactList: View {
    let systems: [SystemSummary]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(systems.enumerated()), id: \.element.id) { index, system in
                if index > 0 { Divider().opacity(0.6) }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        StatusDot(status: system.status)
                        Text(system.name).font(.system(size: 11.5, weight: .medium)).lineLimit(1)
                    }
                    if system.status == .up {
                        HStack(spacing: 4) {
                            StatPill(label: "CPU", value: system.cpu)
                            StatPill(label: "MEM", value: system.memory)
                            StatPill(label: "DISK", value: system.disk)
                        }
                    } else {
                        StatPill(label: system.status.rawValue.capitalized, value: nil, tint: system.status.color)
                    }
                }
                .padding(.vertical, 5)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct StatPill: View {
    let label: String
    let value: Double?
    var tint: Color? = nil

    private var color: Color? {
        if let tint { return tint }
        guard let value else { return nil }
        if value >= 90 { return .red }
        if value >= 75 { return .orange }
        return nil
    }

    var body: some View {
        Text(value.map { "\(label) \(Int($0.rounded()))%" } ?? label)
            .font(.system(size: 9.5, weight: .semibold)).monospacedDigit()
            .foregroundStyle(color ?? .secondary)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background((color ?? .gray).opacity(0.18), in: Capsule())
    }
}

struct GlanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BeszelGlance", provider: GlanceProvider()) { entry in
            GlanceWidgetView(entry: entry)
        }
        .configurationDisplayName("Beszel")
        .description("Status and load for each machine.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct GlanceWidgetBundle: WidgetBundle {
    var body: some Widget {
        GlanceWidget()
    }
}

extension Snapshot {
    static let sample = Snapshot(fetchedAt: .now, systems: [
        SystemSummary(id: "1", name: "atlas", status: .up, cpu: 23, memory: 61, disk: 48, temperature: 52, failedServices: 0, unhealthyContainers: 0, alerts: []),
        SystemSummary(id: "2", name: "nova", status: .up, cpu: 71, memory: 82, disk: 35, temperature: 64, failedServices: 0, unhealthyContainers: 0, alerts: []),
        SystemSummary(id: "3", name: "orion", status: .down, cpu: nil, memory: nil, disk: nil, temperature: nil, failedServices: 0, unhealthyContainers: 0, alerts: ["Status"]),
    ], error: nil)
}
