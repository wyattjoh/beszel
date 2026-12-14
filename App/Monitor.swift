import Foundation
import WidgetKit
import os

/// Polls the hub, publishes the latest snapshot, and hands it to the widget.
@MainActor
final class Monitor: ObservableObject {
    @Published private(set) var snapshot: Snapshot? = SnapshotStore.load()
    @Published private(set) var isRefreshing = false

    private var client: HubClient?
    private var clientConfig: HubConfig?
    private var loop: Task<Void, Never>?
    private var lastWidgetReload = Date.distantPast
    /// While the dropdown is open, poll at this interval instead of the configured one.
    private var menuOpen = false
    private static let openInterval = 5
    private var refreshToken: Int32 = 0

    init() {
        refreshToken = RefreshSignal.observe(RefreshSignal.request) { [weak self] in
            Logger(subsystem: Bundle.main.bundleIdentifier ?? "BeszelGlance", category: "refresh").notice("refresh signal received")
            Task {
                await self?.refresh()
                RefreshSignal.post(RefreshSignal.done)
            }
        }
    }

    var hasIssue: Bool { snapshot?.hasIssue ?? false }

    func start() {
        loop?.cancel()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                let seconds = self?.menuOpen == true ? Self.openInterval : Settings.refreshInterval
                try? await Task.sleep(for: .seconds(seconds))
            }
        }
    }

    /// Restarts the loop so the switch takes effect now, not after the current sleep.
    func setMenuOpen(_ open: Bool) {
        guard open != menuOpen else { return }
        menuOpen = open
        start()
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        guard let config = Settings.config else {
            publish(Snapshot(fetchedAt: .now, systems: [], error: HubError.notConfigured.localizedDescription))
            return
        }
        if config != clientConfig {
            client = HubClient(config: config)
            clientConfig = config
        }
        do {
            let systems = try await client!.fetchSystems()
            publish(Snapshot(fetchedAt: .now, systems: systems, error: nil))
        } catch {
            // Keep the last good numbers visible, flagged with the error.
            publish(Snapshot(fetchedAt: snapshot?.fetchedAt ?? .now, systems: snapshot?.systems ?? [], error: error.localizedDescription))
        }
    }

    private func publish(_ next: Snapshot) {
        let changed = next.signature != snapshot?.signature
        snapshot = next
        SnapshotStore.save(next)
        // WidgetKit budgets reloads, so skip them unless something visible changed or it's been a while.
        if changed || Date.now.timeIntervalSince(lastWidgetReload) > 300 {
            WidgetCenter.shared.reloadAllTimelines()
            lastWidgetReload = .now
        }
    }
}
