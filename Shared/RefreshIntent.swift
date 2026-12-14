import AppIntents
import os

/// Asks the app to fetch and waits for it, so WidgetKit's post-intent reload
/// shows fresh data. Compiled into both targets: the system resolves the
/// intent through the app's App Intents metadata.
struct RefreshIntent: AppIntent {
    static let title: LocalizedStringResource = "Refresh Beszel"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let log = Logger(subsystem: "com.example.BeszelGlance", category: "refresh")
        log.notice("refresh intent: requesting")
        await RefreshSignal.requestAndWait(timeout: .seconds(4))
        log.notice("refresh intent: finished")
        return .result()
    }
}
