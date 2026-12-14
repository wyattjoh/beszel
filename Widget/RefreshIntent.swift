import AppIntents

/// Runs in the widget extension: signals the app, then waits briefly for its
/// new snapshot so WidgetKit's post-intent reload picks it up.
struct RefreshIntent: AppIntent {
    static let title: LocalizedStringResource = "Refresh Beszel"

    func perform() async throws -> some IntentResult {
        let before = SnapshotStore.load()?.fetchedAt
        RefreshSignal.post()
        for _ in 0..<20 {
            try await Task.sleep(for: .milliseconds(200))
            if SnapshotStore.load()?.fetchedAt != before { break }
        }
        return .result()
    }
}
