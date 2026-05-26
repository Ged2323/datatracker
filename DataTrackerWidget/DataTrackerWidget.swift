import WidgetKit
import SwiftUI

// Mirrors DataTracker/Models/WidgetSnapshot.swift — keep in sync.
struct WidgetSnapshot: Codable {
    var usageGB: Double
    var limitGB: Double
    var daysRemaining: Int
    var cycleEndDate: Date
    var planName: String
    var lastUpdated: Date
    var statusText: String
    var burnRateGB: Double

    var percentUsed: Double { guard limitGB > 0 else { return 0 }; return min(1.0, usageGB / limitGB) }
    var gbRemaining: Double { max(0, limitGB - usageGB) }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        usageGB       = try c.decode(Double.self, forKey: .usageGB)
        limitGB       = try c.decode(Double.self, forKey: .limitGB)
        daysRemaining = try c.decode(Int.self,    forKey: .daysRemaining)
        cycleEndDate  = try c.decode(Date.self,   forKey: .cycleEndDate)
        planName      = try c.decode(String.self, forKey: .planName)
        lastUpdated   = try c.decode(Date.self,   forKey: .lastUpdated)
        statusText    = (try? c.decode(String.self, forKey: .statusText)) ?? "On Track"
        burnRateGB    = (try? c.decode(Double.self, forKey: .burnRateGB)) ?? 0
    }

    init(usageGB: Double, limitGB: Double, daysRemaining: Int, cycleEndDate: Date,
         planName: String, lastUpdated: Date, statusText: String, burnRateGB: Double) {
        self.usageGB = usageGB; self.limitGB = limitGB; self.daysRemaining = daysRemaining
        self.cycleEndDate = cycleEndDate; self.planName = planName; self.lastUpdated = lastUpdated
        self.statusText = statusText; self.burnRateGB = burnRateGB
    }
}

struct DataEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct DataTrackerProvider: TimelineProvider {
    func placeholder(in context: Context) -> DataEntry {
        DataEntry(date: .now, snapshot: WidgetSnapshot(
            usageGB: 7.3, limitGB: 15, daysRemaining: 10,
            cycleEndDate: Date(timeIntervalSinceNow: 10 * 86400),
            planName: "My Plan", lastUpdated: .now,
            statusText: "On Track", burnRateGB: 0.3
        ))
    }

    func getSnapshot(in context: Context, completion: @escaping (DataEntry) -> Void) {
        completion(DataEntry(date: .now, snapshot: readSnapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DataEntry>) -> Void) {
        let entry = DataEntry(date: .now, snapshot: readSnapshot())
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: .now) ?? .now
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func readSnapshot() -> WidgetSnapshot? {
        guard let defaults = UserDefaults(suiteName: "group.com.uplearned.DataTracker"),
              let data = defaults.data(forKey: "widgetSnapshot") else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}

struct DataTrackerWidgetEntryView: View {
    var entry: DataEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        if let snapshot = entry.snapshot {
            switch family {
            case .accessoryCircular:
                CircularWidgetView(snapshot: snapshot)
            default:
                SmallWidgetView(snapshot: snapshot)
            }
        } else {
            VStack(spacing: 6) {
                Image(systemName: "antenna.radiowaves.left.and.right.slash")
                    .font(.title2)
                Text("No Plan Set")
                    .font(.caption)
            }
            .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Small Widget

private struct SmallWidgetView: View {
    let snapshot: WidgetSnapshot

    private var ringColor: Color {
        switch snapshot.percentUsed {
        case ..<0.75: return .green
        case ..<0.90: return .orange
        default:      return .red
        }
    }

    private var statusColor: Color {
        switch snapshot.statusText {
        case "Critical":    return .red
        case "Over Pace":   return .orange
        case "No Data Yet": return .secondary
        default:            return .green
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(snapshot.planName)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 4)

            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: snapshot.percentUsed)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(String(format: "%.0f%%", snapshot.percentUsed * 100))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
            }
            .frame(width: 68, height: 68)

            Spacer(minLength: 4)

            Text(String(format: "%.2f GB left", snapshot.gbRemaining))
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.8)
                .lineLimit(1)

            Spacer(minLength: 4)

            HStack {
                Text(snapshot.statusText)
                    .font(.system(size: 10, weight: .semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(statusColor.opacity(0.2), in: Capsule())
                    .foregroundStyle(statusColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer()
                Text("\(snapshot.daysRemaining)d")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
    }
}

// MARK: - Circular Lock Screen Widget

private struct CircularWidgetView: View {
    let snapshot: WidgetSnapshot

    private var gaugeColor: Color {
        switch snapshot.percentUsed {
        case ..<0.75: return .green
        case ..<0.90: return .orange
        default:      return .red
        }
    }

    var body: some View {
        Gauge(value: snapshot.percentUsed) {
            Image(systemName: "antenna.radiowaves.left.and.right")
        } currentValueLabel: {
            Text(String(format: "%.0f%%", snapshot.percentUsed * 100))
                .font(.system(size: 11, weight: .bold))
        }
        .gaugeStyle(.accessoryCircular)
        .tint(gaugeColor)
    }
}

// MARK: - Widget Config

struct DataTrackerWidget: Widget {
    let kind = "DataTrackerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DataTrackerProvider()) { entry in
            DataTrackerWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Data Tracker")
        .description("See your cellular data usage at a glance.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}
