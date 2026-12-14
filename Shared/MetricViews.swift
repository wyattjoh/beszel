import SwiftUI
import WidgetKit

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

/// Green below 75%, orange to 90%, red above.
private func loadTint(_ value: Double?) -> Color {
    guard let value else { return .secondary }
    if value >= 90 { return .red }
    if value >= 75 { return .orange }
    return .accentColor
}

struct StatusDot: View {
    let status: SystemStatus

    var body: some View {
        Circle()
            .fill(status.color)
            .frame(width: 7, height: 7)
            .background(Circle().fill(status.color.opacity(0.22)).frame(width: 13, height: 13))
    }
}

/// The fleet's one-line verdict: healthy, needs attention, or unreachable.
struct FleetVerdict: View {
    enum Style { case banner, tile, strip }

    let snapshot: Snapshot
    var style = Style.banner
    /// Square edges for a banner that runs to the container's edges; pad to match the content below.
    var bleed: EdgeInsets? = nil
    private var vertical: Bool { style == .tile }

    private var shape: AnyShape {
        bleed == nil ? AnyShape(RoundedRectangle(cornerRadius: style == .strip ? 9 : 12, style: .continuous)) : AnyShape(Rectangle())
    }

    private var fill: LinearGradient {
        LinearGradient(colors: [tone.opacity(0.28), tone.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var tone: Color {
        if snapshot.error != nil { return .orange }
        return snapshot.issueCount > 0 ? .red : .green
    }

    private var title: String {
        if snapshot.error != nil { return "Can't reach hub" }
        let count = snapshot.issueCount
        return count > 0 ? "\(count) need\(count == 1 ? "s" : "") attention" : "All systems healthy"
    }

    private var subtitle: String {
        if let error = snapshot.error { return error }
        return "\(snapshot.upCount) of \(snapshot.systems.count) up · avg CPU \(Int(snapshot.averageCPU.rounded()))%"
    }

    var body: some View {
        if style == .strip { strip } else { full }
    }

    /// One line: icon, verdict, counts. For widgets that need the room for systems.
    private var strip: some View {
        HStack(spacing: 7) {
            VerdictIcon(tone: tone, size: 18)
            Text(title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            Spacer(minLength: 4)
            Text(snapshot.error == nil ? "\(snapshot.upCount)/\(snapshot.systems.count) up" : "offline")
                .font(.system(size: 10.5)).foregroundStyle(.secondary)
        }
        .padding(bleed ?? EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8))
        .background(fill, in: shape)
    }

    private var full: some View {
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            VerdictIcon(tone: tone, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .semibold)).lineLimit(2)
                Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(vertical ? 3 : 2)
            }
            if !vertical { Spacer(minLength: 0) }
        }
        .padding(bleed ?? EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
        .frame(maxWidth: .infinity, maxHeight: vertical ? .infinity : nil, alignment: .topLeading)
        .background(fill, in: shape)
    }
}

/// The verdict's check or exclamation in a tinted circle. Outside full color
/// (a desktop widget in the background), the system flattens every color to
/// one tint, so the glyph is cut out of the circle instead of drawn on top.
struct VerdictIcon: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    let tone: Color
    let size: CGFloat

    private var glyph: String { tone == .green ? "checkmark" : "exclamationmark" }

    var body: some View {
        if renderingMode == .fullColor {
            Image(systemName: glyph)
                .font(.system(size: size * 0.45, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(tone, in: Circle())
        } else {
            Image(systemName: glyph + ".circle.fill")
                .font(.system(size: size))
                .foregroundStyle(tone)
                .frame(width: size, height: size)
        }
    }
}

/// One stat on its own line: label, a bar tinted by load, and the value.
struct MetricRow: View {
    let label: String
    let value: Double?

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .foregroundStyle(.secondary)
                .frame(width: 30, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule().fill(loadTint(value)).frame(width: geo.size.width * min(max((value ?? 0) / 100, 0), 1))
                }
            }
            .frame(height: 4)
            Text(value.map { "\(Int($0.rounded()))%" } ?? "–")
                .monospacedDigit()
                .foregroundStyle(loadTint(value) == .accentColor ? Color.primary : loadTint(value))
                .frame(width: 30, alignment: .trailing)
        }
        .font(.system(size: 10.5, weight: .medium))
    }
}

/// A system's name, problems, and each stat on its own row.
struct SystemSection: View {
    let system: SystemSummary
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 5) {
            HStack(spacing: 7) {
                StatusDot(status: system.status)
                Text(system.name).font(.system(size: compact ? 11.5 : 12.5, weight: .medium)).lineLimit(1)
                Spacer(minLength: 0)
                if system.status != .up {
                    Text(system.status.rawValue.capitalized)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(system.status.color)
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(system.status.color.opacity(0.2), in: Capsule())
                } else if let temperature = system.temperature {
                    Text("\(Int(temperature.rounded()))°C")
                        .font(.system(size: 10.5)).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            if let issue = issueText {
                Text(issue).font(.system(size: 10)).foregroundStyle(.red).lineLimit(1).padding(.leading, 14)
            }
            if system.status == .up {
                VStack(spacing: compact ? 3 : 4) {
                    MetricRow(label: "CPU", value: system.cpu)
                    MetricRow(label: "MEM", value: system.memory)
                    MetricRow(label: "DISK", value: system.disk)
                }
                .padding(.leading, 14)
            }
        }
        .padding(.vertical, compact ? 5 : 8)
    }

    private var issueText: String? {
        // A down system's Status alert repeats what the badge already says.
        var parts = system.alerts.filter { !(system.status == .down && $0 == "Status") }.map { "\($0) alert" }
        if system.failedServices > 0 { parts.append(plural(system.failedServices, "failed service")) }
        if system.unhealthyContainers > 0 { parts.append(plural(system.unhealthyContainers, "container issue")) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func plural(_ count: Int, _ noun: String) -> String {
        "\(count) \(noun)\(count == 1 ? "" : "s")"
    }
}

/// Sections separated by hairlines, problems first.
struct SystemSectionList: View {
    let systems: [SystemSummary]
    var compact = false

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(systems.enumerated()), id: \.element.id) { index, system in
                if index > 0 { Divider().opacity(0.6) }
                SystemSection(system: system, compact: compact)
            }
        }
    }
}

/// One line per system: name, then compact stat badges.
struct SystemBadgeList: View {
    let systems: [SystemSummary]
    var rowPadding: CGFloat = 4
    /// Name and load averages on one line, the stat pills on a second.
    var twoLine = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(systems.enumerated()), id: \.element.id) { index, system in
                if index > 0 { Divider().opacity(0.6) }
                Group {
                    if twoLine { twoLineRow(system) } else { oneLineRow(system) }
                }
                .padding(.vertical, rowPadding)
            }
            Spacer(minLength: 0)
        }
    }

    private func oneLineRow(_ system: SystemSummary) -> some View {
        HStack(spacing: 6) {
            nameLabel(system)
            Spacer(minLength: 4)
            if system.status == .up { pills(system) } else { statusPill(system) }
        }
    }

    private func twoLineRow(_ system: SystemSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                nameLabel(system)
                Spacer(minLength: 4)
                if system.status != .up {
                    statusPill(system)
                } else if let load = system.loadAverage {
                    LoadAverageLabel(load: load, threads: system.threads)
                }
            }
            if system.status == .up {
                HStack(spacing: 4) {
                    Spacer(minLength: 0)
                    pills(system)
                }
            }
        }
    }

    private func nameLabel(_ system: SystemSummary) -> some View {
        HStack(spacing: 6) {
            StatusDot(status: system.status)
            Text(system.name)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(system.hasIssue && system.status == .up ? Color.red : Color.primary)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func pills(_ system: SystemSummary) -> some View {
        StatPill(label: "CPU", icon: "cpu", value: system.cpu)
        StatPill(label: "MEM", icon: "memorychip", value: system.memory)
        StatPill(label: "DISK", icon: "internaldrive", value: system.disk)
    }

    private func statusPill(_ system: SystemSummary) -> some View {
        StatPill(label: system.status.rawValue.capitalized, value: nil, tint: system.status.color)
    }
}

/// "1.20 0.95 0.80": the 1, 5 and 15 minute load averages, tinted by the
/// 1 minute load per logical CPU on the same scale as the stat pills.
struct LoadAverageLabel: View {
    let load: [Double]
    let threads: Int?

    private var tint: Color {
        guard let threads, let first = load.first else { return .secondary }
        return StatPill.tint(for: first / Double(threads) * 100) ?? .secondary
    }

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "gauge.with.dots.needle.33percent").font(.system(size: 9, weight: .semibold))
            Text(load.map { String(format: "%.2f", $0) }.joined(separator: " "))
        }
        .font(.system(size: 10, weight: .medium)).monospacedDigit()
        .foregroundStyle(tint)
        .fixedSize()
        .accessibilityLabel("Load average " + load.map { String(format: "%.2f", $0) }.joined(separator: ", "))
    }
}

struct StatPill: View {
    let label: String
    /// SF Symbol shown in place of the label when there's a value.
    var icon: String? = nil
    let value: Double?
    var tint: Color? = nil

    private var color: Color? { tint ?? Self.tint(for: value) }

    /// Green when healthy, orange from 75%, red from 90%.
    static func tint(for value: Double?) -> Color? {
        guard let value else { return nil }
        if value >= 90 { return .red }
        if value >= 75 { return .orange }
        return .green
    }

    var body: some View {
        HStack(spacing: 3) {
            if let icon, let value {
                Image(systemName: icon).font(.system(size: 8.5, weight: .semibold))
                Text("\(Int(value.rounded()))%")
            } else {
                Text(value.map { "\(label) \(Int($0.rounded()))%" } ?? label)
            }
        }
            .font(.system(size: 9.5, weight: .semibold)).monospacedDigit()
            .accessibilityLabel(value.map { "\(label) \(Int($0.rounded())) percent" } ?? label)
            .foregroundStyle(color ?? .secondary)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background((color ?? .gray).opacity(0.18), in: Capsule())
            .fixedSize()
    }
}

/// "Updated 7:10 PM" along the bottom of a widget.
struct UpdatedFooter: View {
    let date: Date

    var body: some View {
        Text("Updated \(date, style: .time)")
            .font(.system(size: 9.5))
            .foregroundStyle(.tertiary)
            .invalidatableContent()
    }
}
