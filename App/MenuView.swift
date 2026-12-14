import SwiftUI

struct MenuView: View {
    @EnvironmentObject private var monitor: Monitor
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let snapshot = monitor.snapshot {
                FleetVerdict(snapshot: snapshot, bleed: EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14))
            }
            VStack(alignment: .leading, spacing: 8) {
                if let systems = monitor.snapshot?.sortedSystems, !systems.isEmpty {
                    ScrollView {
                        SystemSectionList(systems: systems)
                    }
                    .frame(maxHeight: 520)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                footer
            }
            .padding(EdgeInsets(top: 4, leading: 14, bottom: 12, trailing: 14))
        }
        .frame(width: 320)
        .background(WindowVisibilityReader { monitor.setMenuOpen($0) })
        .onDisappear { monitor.setMenuOpen(false) }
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

/// Reports whether the hosting window is on screen. MenuBarExtra keeps its
/// view alive between openings, so onAppear alone misses later opens.
private struct WindowVisibilityReader: NSViewRepresentable {
    let onChange: (Bool) -> Void

    func makeNSView(context: Context) -> NSView { Tracker(onChange: onChange) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class Tracker: NSView {
        private let onChange: (Bool) -> Void
        private var observers: [NSObjectProtocol] = []

        init(onChange: @escaping (Bool) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard let window else { return }
            let names = [NSWindow.didChangeOcclusionStateNotification, NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification]
            observers = names.map { name in
                NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in self?.report() }
            }
            report()
        }

        private func report() {
            guard let window else { return }
            onChange(window.isVisible && window.occlusionState.contains(.visible))
        }
    }
}
