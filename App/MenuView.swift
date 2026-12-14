import SwiftUI

struct MenuView: View {
    @EnvironmentObject private var monitor: Monitor
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if let error = monitor.snapshot?.error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let systems = monitor.snapshot?.systems, !systems.isEmpty {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(systems) { SystemRow(system: $0) }
                    }
                }
                .frame(maxHeight: 420)
                .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            footer
        }
        .padding(12)
        .frame(width: 380)
        .task { await monitor.refresh() }
    }

    private var header: some View {
        HStack {
            Text("Beszel").font(.headline)
            if let snapshot = monitor.snapshot, !snapshot.systems.isEmpty {
                Text("\(snapshot.upCount)/\(snapshot.systems.count) up")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            if monitor.isRefreshing {
                ProgressView().controlSize(.small)
            } else {
                Button { Task { await monitor.refresh() } } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless)
            }
        }
    }

    private var footer: some View {
        HStack {
            if let fetchedAt = monitor.snapshot?.fetchedAt {
                Text("Updated \(fetchedAt, style: .relative) ago")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let url = URL(string: Settings.hubURL), url.host != nil {
                Link("Open Hub", destination: url).font(.caption)
            }
            Button("Settings…") {
                openWindow(id: "settings")
                NSApp.activate(ignoringOtherApps: true)
            }
            .font(.caption)
            Button("Quit") { NSApp.terminate(nil) }
                .font(.caption)
        }
        .buttonStyle(.borderless)
    }
}
