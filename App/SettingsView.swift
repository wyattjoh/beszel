import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var monitor: Monitor
    @State private var hubURL = Settings.hubURL
    @State private var email = Settings.email
    @State private var password = Settings.password
    @State private var interval = Settings.refreshInterval

    var body: some View {
        Form {
            TextField("Hub URL", text: $hubURL, prompt: Text("https://beszel.example.com"))
            TextField("Email", text: $email)
            SecureField("Password", text: $password)
            Picker("Refresh every", selection: $interval) {
                ForEach([15, 30, 60, 120, 300], id: \.self) { Text("\($0) s").tag($0) }
            }
            HStack {
                if let error = monitor.snapshot?.error, !monitor.isRefreshing {
                    Text(error).font(.caption).foregroundStyle(.red)
                } else if let snapshot = monitor.snapshot, !snapshot.systems.isEmpty, !monitor.isRefreshing {
                    Text("Connected: \(snapshot.systems.count) systems").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Save") { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(monitor.isRefreshing)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
    }

    private func save() {
        Settings.hubURL = hubURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        Settings.email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        Settings.password = password
        Settings.refreshInterval = interval
        monitor.start()
    }
}
