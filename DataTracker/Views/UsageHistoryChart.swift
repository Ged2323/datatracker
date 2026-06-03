import SwiftUI
import Charts
import SwiftData

struct UsageHistoryChart: View {
    let plan: DataPlan

    @Query(sort: \DailyUsageRecord.date)
    private var dailyRecords: [DailyUsageRecord]

    @Query(sort: \PastCycle.startDate)
    private var pastCycles: [PastCycle]

    @State private var mode: ChartMode = .daily
    @AppStorage("chartTimeRange") private var timeRange: TimeRange = .month

    enum ChartMode: String, CaseIterable {
        case daily = "Daily"
        case cycles = "Cycles"
    }

    enum TimeRange: String, CaseIterable {
        case week = "Week"
        case month = "Month"
        case year = "Year"

        var days: Int {
            switch self {
            case .week:  return 7
            case .month: return 30
            case .year:  return 365
            }
        }
    }

    // MARK: - Derived data

    private var dailyBudgetGB: Double { plan.remainingDailyBudgetGB }

    private var filteredRecords: [DailyUsageRecord] {
        let cutoff: Date
        if timeRange == .month {
            cutoff = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: .now)) ?? .now
        } else {
            cutoff = Calendar.current.date(byAdding: .day, value: -timeRange.days, to: .now) ?? .now
        }
        return dailyRecords.filter { $0.date >= cutoff }
    }

    // MARK: - Cycle data

    private struct CycleBar: Identifiable {
        let id = UUID()
        let label: String
        let usageGB: Double
        let limitGB: Double
        let isCurrent: Bool

        var barColor: Color {
            if isCurrent { return .blue }
            let pct = limitGB > 0 ? usageGB / limitGB : 0
            if pct >= 0.9 { return .red }
            if pct >= 0.75 { return .orange }
            return .green
        }
    }

    private var cycleData: [CycleBar] {
        var items = pastCycles.suffix(5).map { c in
            CycleBar(
                label: c.startDate.formatted(.dateTime.month(.abbreviated).year(.twoDigits)),
                usageGB: c.totalUsageGB,
                limitGB: c.limitGB,
                isCurrent: false
            )
        }
        items.append(CycleBar(
            label: "Now",
            usageGB: plan.cycleUsageGB,
            limitGB: plan.dataLimitGB,
            isCurrent: true
        ))
        return items
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Usage History")
                    .font(.headline)
                Spacer()
                Picker("Mode", selection: $mode) {
                    ForEach(ChartMode.allCases, id: \.self) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 140)
            }
            .padding(.horizontal)

            if mode == .daily {
                if filteredRecords.isEmpty {
                    emptyState
                } else {
                    timeRangePicker
                    DailyBarChartUIView(
                        records: filteredRecords,
                        budgetGB: dailyBudgetGB,
                        burnRateGB: plan.dailyBurnRateGB,
                        visibleDays: timeRange.days
                    )
                    .frame(height: 200)
                    .padding(.horizontal, 8)
                    .simultaneousGesture(DragGesture(minimumDistance: 0))
                }
            } else {
                cycleChart
            }
        }
        .padding(.vertical, 12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
    }

    // MARK: - Sub-views

    private var emptyState: some View {
        Text("No daily data yet — open app each day to record usage.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 140)
            .multilineTextAlignment(.center)
            .padding(.horizontal)
    }

    private var timeRangePicker: some View {
        Picker("Range", selection: $timeRange) {
            ForEach(TimeRange.allCases, id: \.self) { r in
                Text(r.rawValue).tag(r)
            }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal)
    }

    // MARK: - Cycles Chart (Apple Charts — no zoom needed for ~6 bars)

    private var cycleChart: some View {
        Chart {
            ForEach(cycleData) { bar in
                BarMark(
                    x: .value("Cycle", bar.label),
                    y: .value("GB", bar.usageGB)
                )
                .foregroundStyle(bar.barColor.gradient)
                .cornerRadius(5)
            }
            RuleMark(y: .value("Limit", plan.dataLimitGB))
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                .foregroundStyle(.secondary.opacity(0.7))
                .annotation(position: .top, alignment: .trailing) {
                    Text(String(format: "%.0f GB limit", plan.dataLimitGB))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
        }
        .chartYScale(domain: 0...(max(plan.dataLimitGB, cycleData.map(\.usageGB).max() ?? 0) * 1.15))
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { v in
                AxisGridLine()
                AxisValueLabel {
                    if let gb = v.as(Double.self) {
                        Text("\(Int(gb))GB").font(.caption2)
                    }
                }
            }
        }
        .frame(height: 200)
        .padding(.horizontal)
    }
}
