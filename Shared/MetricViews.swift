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

/// A labelled percentage with a thin bar, tinted by load.
struct MetricGauge: View {
    let label: String
    let value: Double?

    private var tint: Color {
        guard let value else { return .secondary }
        if value >= 90 { return .red }
        if value >= 75 { return .orange }
        return .accentColor
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 2) {
                Text(label).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text(value.map { "\(Int($0.rounded()))%" } ?? "–").monospacedDigit()
            }
            .font(.system(size: 9, weight: .medium))
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule().fill(tint).frame(width: geo.size.width * min(max((value ?? 0) / 100, 0), 1))
                }
            }
            .frame(height: 3)
        }
    }
}

struct SystemRow: View {
    let system: SystemSummary
    var showsTemperature = true

    var body: some View {
        HStack(spacing: 8) {
            StatusDot(status: system.status)
            VStack(alignment: .leading, spacing: 1) {
                Text(system.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                if let issue = issueText {
                    Text(issue).font(.system(size: 9)).foregroundStyle(.red).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if system.status == .up {
                HStack(spacing: 6) {
                    MetricGauge(label: "CPU", value: system.cpu)
                    MetricGauge(label: "MEM", value: system.memory)
                    MetricGauge(label: "DSK", value: system.disk)
                }
                .frame(width: 150)
                if showsTemperature {
                    Text(system.temperature.map { "\(Int($0.rounded()))°" } ?? "")
                        .font(.system(size: 10)).monospacedDigit().foregroundStyle(.secondary)
                        .frame(width: 28, alignment: .trailing)
                }
            } else {
                Text(system.status.rawValue.capitalized)
                    .font(.system(size: 10, weight: .medium)).foregroundStyle(system.status.color)
            }
        }
    }

    private var issueText: String? {
        var parts = system.alerts
        if system.failedServices > 0 { parts.append("\(system.failedServices) failed services") }
        if system.unhealthyContainers > 0 { parts.append("\(system.unhealthyContainers) container issues") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
