import SwiftUI
import SwiftData

struct HomeView: View {
    @Bindable var plan: DataPlan
    @Environment(\.modelContext) private var context
    @State private var showSettings = false

    private var gbRemaining: Double { max(0, plan.dataLimitGB - plan.cycleUsageGB) }
    private var daysFraction: Double {
        guard plan.cycleLengthDays > 0 else { return 0 }
        return Double(plan.daysRemaining) / Double(plan.cycleLengthDays)
    }

    private var statusText: String {
        guard plan.dailyBurnRateGB > 0 else { return "No Data Yet" }
        if plan.dailyBurnRateGB > plan.remainingDailyBudgetGB * 1.5 { return "Critical" }
        if plan.dailyBurnRateGB > plan.remainingDailyBudgetGB { return "Over Pace" }
        return "On Track"
    }

    private var statusColor: Color {
        switch statusText {
        case "Critical":   return .red
        case "Over Pace":  return .orange
        default:           return .green
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {

                    // ── Hero ring ──────────────────────────────────────────
                    ZStack {
                        RadialGradient(
                            colors: [ringBaseColor.opacity(0.12), Color.clear],
                            center: .center,
                            startRadius: 60,
                            endRadius: 200
                        )
                        .frame(height: 320)

                        VStack(spacing: 8) {
                            UsageRingView(
                                percent: plan.percentUsed,
                                usageGB: plan.cycleUsageGB,
                                limitGB: plan.dataLimitGB
                            )

                            Text(String(format: "%.2f of %.0f GB used this cycle", plan.cycleUsageGB, plan.dataLimitGB))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)

                            Text(statusText)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(statusColor.opacity(0.15), in: Capsule())
                                .foregroundStyle(statusColor)
                        }
                        .padding(.top, 8)
                    }

                    // ── Stat cards ─────────────────────────────────────────
                    HStack(spacing: 12) {
                        StatCard(
                            title: "Days Left",
                            value: "\(plan.daysRemaining)",
                            icon: "calendar",
                            color: .blue
                        )
                        StatCard(
                            title: "Daily Avg",
                            value: String(format: "%.2f GB", plan.dailyBurnRateGB),
                            icon: "chart.line.uptrend.xyaxis",
                            color: .orange
                        )
                        StatCard(
                            title: plan.estimatedRunOutDate != nil ? "Runs Out" : "On Track",
                            value: plan.estimatedRunOutDate.map {
                                $0.formatted(.dateTime.month(.abbreviated).day())
                            } ?? "✓ Safe",
                            icon: plan.estimatedRunOutDate != nil ? "exclamationmark.triangle.fill" : "checkmark.shield.fill",
                            color: plan.estimatedRunOutDate != nil ? .red : .green
                        )
                    }
                    .padding(.horizontal)

                    // ── Cycle timeline ─────────────────────────────────────
                    CycleTimelineRow(plan: plan, daysFraction: daysFraction)
                        .padding(.horizontal)

                    // ── History chart ──────────────────────────────────────
                    UsageHistoryChart(plan: plan)

                    // ── Refresh ────────────────────────────────────────────
                    Button {
                        refresh()
                    } label: {
                        Label("Refresh Usage", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .padding(.horizontal)

                    // #if DEBUG
                    // Button(role: .destructive) {
                    //     loadSampleData()
                    // } label: {
                    //     Label("Load Sample Data", systemImage: "chart.bar.fill")
                    //         .frame(maxWidth: .infinity)
                    // }
                    // .buttonStyle(.bordered)
                    // .controlSize(.large)
                    // .padding(.horizontal)
                    //
                    // Button(role: .destructive) {
                    //     clearSampleData()
                    // } label: {
                    //     Label("Clear All Daily Records", systemImage: "trash")
                    //         .frame(maxWidth: .infinity)
                    // }
                    // .buttonStyle(.bordered)
                    // .controlSize(.large)
                    // .padding(.horizontal)
                    // #endif

                    Spacer().frame(height: 32)
                }
            }
            .navigationTitle(plan.name)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                PlanSetupView(plan: plan)
            }
        }
    }

    private var ringBaseColor: Color {
        switch plan.percentUsed {
        case ..<0.75: return .cyan
        case ..<0.90: return .orange
        default:      return .red
        }
    }

    private func refresh() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        CellularUsageMonitor.rolloverCycleIfNeeded(plan: plan, context: context)
        CellularUsageMonitor.sample(plan: plan, context: context)
        try? context.save()
    }

    #if DEBUG
    private func clearSampleData() {
        let all = (try? context.fetch(FetchDescriptor<DailyUsageRecord>())) ?? []
        all.forEach { context.delete($0) }
        try? context.save()
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
    }

    private func loadSampleData() {
        let cal = Calendar.current
        let budget = plan.cycleLengthDays > 0
            ? plan.dataLimitGB / Double(plan.cycleLengthDays)
            : 0.05

        for dayOffset in stride(from: -59, through: 0, by: 1) {
            guard let date = cal.date(byAdding: .day, value: dayOffset, to: cal.startOfDay(for: .now)) else { continue }

            var descriptor = FetchDescriptor<DailyUsageRecord>(
                predicate: #Predicate { $0.date == date }
            )
            descriptor.fetchLimit = 1
            if (try? context.fetch(descriptor))?.first != nil { continue }

            // Mix of normal, spike, and quiet days
            let roll = Double.random(in: 0...1)
            let usage: Double
            switch roll {
            case ..<0.15: usage = budget * Double.random(in: 0.05...0.3)   // quiet day
            case ..<0.75: usage = budget * Double.random(in: 0.5...1.4)    // normal day
            default:      usage = budget * Double.random(in: 1.5...3.0)    // spike (orange)
            }

            context.insert(DailyUsageRecord(date: date, usageGB: usage))
        }
        try? context.save()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    #endif
}

// MARK: - Stat Card

private struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.callout.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 34, height: 34)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))

            Text(value)
                .font(.title3.weight(.bold))
                .minimumScaleFactor(0.65)
                .lineLimit(1)

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - Cycle Timeline Row

private struct CycleTimelineRow: View {
    let plan: DataPlan
    let daysFraction: Double

    private var barColor: Color {
        switch daysFraction {
        case 0.25...: return .green
        case 0.10...: return .orange
        default:      return .red
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.secondary.opacity(0.12))
                        .frame(height: 6)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(barColor)
                        .frame(width: geo.size.width * daysFraction, height: 6)
                        .animation(.easeInOut, value: daysFraction)
                }
            }
            .frame(height: 6)

            HStack {
                Text(plan.cycleStartDate.formatted(date: .abbreviated, time: .omitted))
                Spacer()
                Text("\(plan.daysRemaining) days remaining")
                Spacer()
                Text(plan.cycleEndDate.formatted(date: .abbreviated, time: .omitted))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
