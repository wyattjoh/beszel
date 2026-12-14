import Foundation

enum HubError: LocalizedError {
    case notConfigured
    case badURL
    case signInFailed(Int)
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .notConfigured: "Set the hub URL, email and password in Settings."
        case .badURL: "The hub URL is not valid."
        case .signInFailed(let code): "Sign-in failed (HTTP \(code)). Check the email and password, and that the hub allows password sign-in."
        case .http(let code): "The hub returned HTTP \(code)."
        }
    }
}

struct HubConfig: Equatable {
    let baseURL: URL
    let email: String
    let password: String
}

/// Reads the Beszel hub's PocketBase API as a normal user.
actor HubClient {
    private let config: HubConfig
    private var token: String?
    private let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 10
        return URLSession(configuration: c)
    }()

    init(config: HubConfig) {
        self.config = config
    }

    func fetchSystems() async throws -> [SystemSummary] {
        async let systems: RecordList<SystemRecord> = get("api/collections/systems/records", [
            "fields": "id,name,status,info",
            "sort": "name",
            "perPage": "500",
        ])
        async let alerts: RecordList<AlertRecord> = get("api/collections/alerts/records", [
            "fields": "system,name",
            "filter": "triggered=true",
            "perPage": "500",
        ])
        let alertsBySystem = Dictionary(grouping: try await alerts.items, by: \.system)
            .mapValues { $0.map(\.name).sorted() }
        return try await systems.items.map { $0.summary(alerts: alertsBySystem[$0.id] ?? []) }
    }

    private func get<T: Decodable>(_ path: String, _ query: [String: String]) async throws -> T {
        var components = URLComponents(url: config.baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        components?.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components?.url else { throw HubError.badURL }

        for attempt in 0..<2 {
            var request = URLRequest(url: url)
            request.setValue(try await validToken(), forHTTPHeaderField: "Authorization")
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 401 || status == 403, attempt == 0 {
                token = nil
                continue
            }
            guard status == 200 else { throw HubError.http(status) }
            return try JSONDecoder().decode(T.self, from: data)
        }
        throw HubError.http(401)
    }

    private func validToken() async throws -> String {
        if let token { return token }
        var request = URLRequest(url: config.baseURL.appendingPathComponent("api/collections/users/auth-with-password"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["identity": config.email, "password": config.password])
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw HubError.signInFailed(status) }
        let fresh = try JSONDecoder().decode(AuthResponse.self, from: data).token
        token = fresh
        return fresh
    }
}

private struct AuthResponse: Decodable {
    let token: String
}

private struct RecordList<T: Decodable>: Decodable {
    let items: [T]
}

private struct AlertRecord: Decodable {
    let system: String
    let name: String
}

private struct SystemRecord: Decodable {
    let id: String
    let name: String
    let status: SystemStatus
    let info: Info?

    /// The hub's compact `info` JSON; keys follow Beszel's system.Info.
    struct Info: Decodable {
        let cpu: Double?
        let mp: Double?
        let dp: Double?
        let dt: Double?
        let sv: [Int]?
        let cn: [Int]?
        let la: [Double]?
        let t: Int?
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        status = (try? c.decode(SystemStatus.self, forKey: .status)) ?? .unknown
        info = try? c.decodeIfPresent(Info.self, forKey: .info)
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, status, info
    }

    func summary(alerts: [String]) -> SystemSummary {
        SystemSummary(
            id: id,
            name: name,
            status: status,
            cpu: info?.cpu,
            memory: info?.mp,
            disk: info?.dp,
            temperature: info?.dt.flatMap { $0 > 0 ? $0 : nil },
            failedServices: info?.sv.flatMap { $0.count > 1 ? $0[1] : nil } ?? 0,
            unhealthyContainers: info?.cn.flatMap { $0.count > 1 ? $0[1] : nil } ?? 0,
            alerts: alerts,
            // Agents that can't read load (Windows) report zeros.
            loadAverage: info?.la.flatMap { $0.count == 3 && $0.contains { $0 > 0 } ? $0 : nil },
            threads: info?.t.flatMap { $0 > 0 ? $0 : nil }
        )
    }
}
