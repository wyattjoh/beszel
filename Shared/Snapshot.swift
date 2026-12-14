import Foundation

enum SystemStatus: String, Codable {
    case up, down, paused, pending, unknown

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = SystemStatus(rawValue: raw) ?? .unknown
    }
}

struct SystemSummary: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let status: SystemStatus
    let cpu: Double?
    let memory: Double?
    let disk: Double?
    let temperature: Double?
    let failedServices: Int
    let unhealthyContainers: Int
    let alerts: [String]

    var hasIssue: Bool {
        status == .down || !alerts.isEmpty || failedServices > 0 || unhealthyContainers > 0
    }
}

/// What the app last fetched from the hub; the widget renders only this.
struct Snapshot: Codable {
    let fetchedAt: Date
    let systems: [SystemSummary]
    let error: String?

    var upCount: Int { systems.filter { $0.status == .up }.count }
    var hasIssue: Bool { error != nil || systems.contains(where: \.hasIssue) }

    /// Coarse fingerprint: reload widgets only when something visible changed.
    var signature: String {
        systems.map { s in
            let bucket = { (v: Double?) in v.map { String(Int($0 / 5)) } ?? "-" }
            return [s.id, s.status.rawValue, bucket(s.cpu), bucket(s.memory), bucket(s.disk), String(s.alerts.count)].joined(separator: ":")
        }.joined(separator: "|") + (error ?? "")
    }
}

enum SnapshotStore {
    private static var fileURL: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String else { return nil }
        return FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("snapshot.json")
    }

    static func load() -> Snapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(Snapshot.self, from: data)
    }

    static func save(_ snapshot: Snapshot) {
        guard let url = fileURL else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
