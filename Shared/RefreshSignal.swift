import Foundation
import notify

/// Lets the widget's refresh button ask the running app for a fetch, and hear
/// back when it lands. The intent runs in the widget extension, which can't
/// call into the app; Darwin notifications cross that boundary. Both bundles
/// carry the same AppGroupID, so the names match.
enum RefreshSignal {
    private static let prefix = Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String ?? "BeszelGlance"
    static let request = prefix + ".refresh"
    static let done = prefix + ".refreshed"

    static func post(_ name: String) {
        notify_post(name)
    }

    /// Calls handler on the main queue for every post; keep the token for the observer's lifetime.
    @discardableResult
    static func observe(_ name: String, _ handler: @escaping () -> Void) -> Int32 {
        var token: Int32 = 0
        notify_register_dispatch(name, &token, .main) { _ in handler() }
        return token
    }

    /// Posts a request and waits for the app's reply, or the timeout.
    static func requestAndWait(timeout: Duration) async {
        let replied = AsyncStream<Void> { continuation in
            var token: Int32 = 0
            notify_register_dispatch(done, &token, .main) { _ in continuation.yield() }
            continuation.onTermination = { _ in notify_cancel(token) }
        }
        post(request)
        await withTaskGroup(of: Void.self) { group in
            group.addTask { for await _ in replied { return } }
            group.addTask { try? await Task.sleep(for: timeout) }
            await group.next()
            group.cancelAll()
        }
    }
}
