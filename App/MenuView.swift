import SwiftUI

struct MenuView: View {
    @EnvironmentObject private var monitor: Monitor
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let snapshot = monitor.snapshot {
                FleetVerdict(snapshot: snapshot)
                if !snapshot.systems.isEmpty {
                    ScrollView {
                        SystemSectionList(systems: snapshot.sortedSystems)
                    }
                    .frame(maxHeight: 520)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            Divider()
            footer
        }
        .padding(12)
        .frame(width: 320)
        .task { await monitor.refresh() }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if monitor.isRefreshing {
                ProgressView().controlSize(.mini)
            } else {
                Button { Task { await monitor.refresh() } } label: { Image(systemName: "arrow.clockwise") }
            }
            if let fetchedAt = monitor.snapshot?.fetchedAt {
                Text("Updated \(fetchedAt, style: .relative) ago").foregroundStyle(.secondary)
            }
            Spacer()
            if let url = URL(string: Settings.hubURL), url.host != nil {
                Link("Open Hub", destination: url)
            }
            Button("Settings…") {
                openWindow(id: "settings")
                NSApp.activate(ignoringOtherApps: true)
            }
            Button("Quit") { NSApp.terminate(nil) }
        }
        .font(.caption)
        .buttonStyle(.borderless)
    }
}
