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
                if family == .systemSmall {
                    SmallSummary(snapshot: snapshot)
                } else {
                    SystemList(snapshot: snapshot, limit: family == .systemMedium ? 4 : 10)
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

private struct SmallSummary: View {
    let snapshot: Snapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: snapshot.hasIssue ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(snapshot.hasIssue ? .orange : .green)
                Text("Beszel").font(.caption.weight(.semibold))
            }
            Text("\(snapshot.upCount)/\(snapshot.systems.count)")
                .font(.system(size: 30, weight: .bold)).monospacedDigit()
            Text("systems up").font(.caption2).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            ForEach(snapshot.systems.filter(\.hasIssue).prefix(2)) { system in
                HStack(spacing: 4) {
                    StatusDot(status: system.status)
                    Text(system.name).font(.caption2).lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct SystemList: View {
    let snapshot: Snapshot
    let limit: Int

    /// Systems with problems first, so they survive the size cutoff.
    private var systems: [SystemSummary] {
        Array(snapshot.systems.sorted { ($0.hasIssue ? 0 : 1, $0.name) < ($1.hasIssue ? 0 : 1, $1.name) }.prefix(limit))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("Beszel").font(.caption.weight(.semibold))
                Text("\(snapshot.upCount)/\(snapshot.systems.count) up").font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Text(snapshot.fetchedAt, style: .time).font(.caption2).foregroundStyle(.secondary)
            }
            ForEach(systems) { SystemRow(system: $0, showsTemperature: false) }
            Spacer(minLength: 0)
        }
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
