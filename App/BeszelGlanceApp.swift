import SwiftUI

@main
struct BeszelGlanceApp: App {
    @StateObject private var monitor = Monitor()

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environmentObject(monitor)
        } label: {
            Image(systemName: monitor.hasIssue ? "exclamationmark.triangle.fill" : "server.rack")
                .task { monitor.start() }
        }
        .menuBarExtraStyle(.window)

        Window("Beszel Glance Settings", id: "settings") {
            SettingsView()
                .environmentObject(monitor)
        }
        .windowResizability(.contentSize)
    }
}
