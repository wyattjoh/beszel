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
    @Environment(\.widgetContentMargins) private var margins
    let entry: GlanceEntry

    /// Sits on the widget's root, not inside FleetVerdict's type-erased layout,
    /// so WidgetKit can find it as an interactive control.
    private var refreshButton: some View {
        Button(intent: RefreshIntent()) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
                .background(.quaternary, in: Circle())
        }
        .buttonStyle(.plain)
        // WidgetKit shows its pending effect here while RefreshIntent runs.
        .invalidatableContent()
    }

    /// Room the verdict leaves on its trailing side for the refresh button.
    private let buttonRoom: CGFloat = 30

    /// The verdict runs to the top and side edges; its text lines up with the content margins.
    private func bannerInsets(vertical: CGFloat) -> EdgeInsets {
        EdgeInsets(top: margins.top, leading: margins.leading, bottom: vertical, trailing: margins.trailing + buttonRoom)
    }

    var body: some View {
        Group {
            if let snapshot = entry.snapshot, !snapshot.systems.isEmpty {
                switch family {
                case .systemSmall:
                    FleetVerdict(snapshot: snapshot, style: .tile, bleed: margins)
                        .overlay(alignment: .bottomLeading) {
                            UpdatedFooter(date: snapshot.fetchedAt).padding(margins)
                        }
                case .systemMedium:
                    VStack(alignment: .leading, spacing: 4) {
                        FleetVerdict(snapshot: snapshot, style: .strip, bleed: bannerInsets(vertical: 8))
                        SystemBadgeList(systems: Array(snapshot.sortedSystems.prefix(4)), rowPadding: 3)
                            .padding(.horizontal, margins.leading)
                        UpdatedFooter(date: snapshot.fetchedAt)
                            .padding(.horizontal, margins.leading)
                            .padding(.bottom, 10)
                    }
                default:
                    VStack(alignment: .leading, spacing: 4) {
                        FleetVerdict(snapshot: snapshot, bleed: bannerInsets(vertical: 14))
                        SystemBadgeList(systems: Array(snapshot.sortedSystems.prefix(5)), twoLine: true)
                            .padding(.horizontal, margins.leading)
                        UpdatedFooter(date: snapshot.fetchedAt)
                            .padding(.horizontal, margins.leading)
                            .padding(.bottom, margins.bottom)
                    }
                }
            } else {
                VStack(spacing: 4) {
                    Image("MenuBarIcon").renderingMode(.template)
                    Text(entry.snapshot?.error ?? "Open Beszel Glance to connect.")
                        .font(.caption).multilineTextAlignment(.center).foregroundStyle(.secondary)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            if entry.snapshot?.systems.isEmpty == false {
                refreshButton.padding(.top, family == .systemMedium ? margins.top - 2 : margins.top)
                    .padding(.trailing, margins.trailing)
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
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
        .contentMarginsDisabled()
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
