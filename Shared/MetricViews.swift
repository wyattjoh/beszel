import SwiftUI

extension SystemStatus {
    var color: Color {
        switch self {
        case .up: .green
        case .down: .red
        case .paused: .gray
        case .pending, .unknown: .yellow
        }
    }
}

struct StatusDot: View {
    let status: SystemStatus

    var body: some View {
        Circle().fill(status.color).frame(width: 8, height: 8)
    }
}

/// One stat on its own line: label, a bar tinted by load, and the value.
struct MetricRow: View {
    let label: String
    let value: Double?

    private var tint: Color {
        guard let value else { return .secondary }
        if value >= 90 { return .red }
        if value >= 75 { return .orange }
        return .accentColor
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .foregroundStyle(.secondary)
                .frame(width: 30, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule().fill(tint).frame(width: geo.size.width * min(max((value ?? 0) / 100, 0), 1))
                }
            }
            .frame(height: 4)
            Text(value.map { "\(Int($0.rounded()))%" } ?? "–")
                .monospacedDigit()
                .frame(width: 30, alignment: .trailing)
        }
        .font(.system(size: 10, weight: .medium))
    }
}

/// A system's name, problems and stats, grouped in a card.
struct SystemCard: View {
    let system: SystemSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                StatusDot(status: system.status)
                Text(system.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 0)
                if system.status == .up, let temperature = system.temperature {
                    Text("\(Int(temperature.rounded()))°C")
                        .font(.system(size: 10)).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            if let issue = issueText {
                Text(issue).font(.system(size: 9)).foregroundStyle(.red).lineLimit(1)
            }
            if system.status == .up {
                MetricRow(label: "CPU", value: system.cpu)
                MetricRow(label: "MEM", value: system.memory)
                MetricRow(label: "DISK", value: system.disk)
            } else {
                Text(system.status.rawValue.capitalized)
                    .font(.system(size: 10, weight: .medium)).foregroundStyle(system.status.color)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var issueText: String? {
        // A down system's Status alert repeats what the card already says.
        var parts = system.alerts.filter { !(system.status == .down && $0 == "Status") }
        if system.failedServices > 0 { parts.append(plural(system.failedServices, "failed service")) }
        if system.unhealthyContainers > 0 { parts.append(plural(system.unhealthyContainers, "container issue")) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func plural(_ count: Int, _ noun: String) -> String {
        "\(count) \(noun)\(count == 1 ? "" : "s")"
    }
}

/// Cards in a grid, problems first so they survive a size cutoff.
struct SystemCardGrid: View {
    let systems: [SystemSummary]
    var columns = 1
    var limit = Int.max

    var body: some View {
        let sorted = systems.sorted { ($0.hasIssue ? 0 : 1, $0.name) < ($1.hasIssue ? 0 : 1, $1.name) }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: columns), spacing: 6) {
            ForEach(sorted.prefix(limit)) { SystemCard(system: $0) }
        }
    }
}
