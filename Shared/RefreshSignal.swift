import Foundation
import notify

/// Lets the widget ask the running app for a fresh fetch. Darwin notifications
/// carry no payload, which is all this needs; the name is app group-prefixed.
enum RefreshSignal {
    private static var name: String {
        (Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String ?? "com.example.BeszelGlance") + ".refresh"
    }

    static func post() {
        notify_post(name)
    }

    /// Calls handler on the main queue for every post; keep the token for the observer's lifetime.
    @discardableResult
    static func observe(_ handler: @escaping () -> Void) -> Int32 {
        var token: Int32 = 0
        notify_register_dispatch(name, &token, .main) { _ in handler() }
        return token
    }
}
