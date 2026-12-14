import SwiftUI

@main
struct BeszelGlanceApp: App {
    @StateObject private var monitor = Monitor()

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environmentObject(monitor)
        } label: {
            Image(monitor.hasIssue ? "MenuBarIconAlert" : "MenuBarIcon")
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
