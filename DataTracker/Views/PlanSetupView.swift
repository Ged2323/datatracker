import SwiftUI
import SwiftData

struct PlanSetupView: View {
    @Bindable var plan: DataPlan
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \PastCycle.startDate, order: .reverse)
    private var pastCycles: [PastCycle]

    @State private var showResetConfirm = false
    @State private var addUsageText = ""
    @AppStorage("dailyDigestEnabled") private var dailyDigestEnabled = false
    @State private var selectedLimitGB: Double = 10
    @State private var useCustomLimit = false
    @State private var customLimitText = ""
    @State private var selectedCycleDays: Int = 30
    @State private var useCustomCycle = false
    @State private var customCycleDaysText = ""

    private let presetLimits: [Double] = [1, 3, 5, 10, 15, 20, 25, 50]
    private let presetCycles: [(label: String, days: Int)] = [
        ("7 days", 7), ("14 days", 14), ("28 days", 28), ("30 days", 30),
        ("60 days", 60), ("90 days", 90), ("180 days", 180), ("1 year", 365)
    ]

    private var resolvedLimitGB: Double {
        useCustomLimit ? (Double(customLimitText) ?? selectedLimitGB) : selectedLimitGB
    }

    private var resolvedCycleDays: Int {
        useCustomCycle ? (Int(customCycleDaysText) ?? selectedCycleDays) : selectedCycleDays
    }

    private var dailyBudgetPreview: String {
        guard resolvedCycleDays > 0, resolvedLimitGB > 0 else { return "" }
        let daily = resolvedLimitGB / Double(resolvedCycleDays)
        if daily < 0.001 { return String(format: "%.4f GB/day", daily) }
        if daily < 0.01  { return String(format: "%.3f GB/day", daily) }
        if daily < 0.1   { return String(format: "%.2f GB/day", daily) }
        return String(format: "%.1f GB/day", daily)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Plan") {
                    TextField("Plan Name", text: $plan.name)
                        .autocorrectionDisabled()

                    Picker("Data Limit", selection: $selectedLimitGB) {
                        ForEach(presetLimits, id: \.self) { limit in
                            Text("\(Int(limit)) GB").tag(limit)
                        }
                    }
                    .disabled(useCustomLimit)
                    .opacity(useCustomLimit ? 0.4 : 1)

                    Toggle("Custom Amount", isOn: $useCustomLimit)

                    if useCustomLimit {
                        HStack {
                            TextField("e.g. 12.5", text: $customLimitText)
                                .keyboardType(.decimalPad)
                            Text("GB").foregroundStyle(.secondary)
                        }
                    }

                    Picker("Cycle Length", selection: $selectedCycleDays) {
                        ForEach(presetCycles, id: \.days) { preset in
                            Text(preset.label).tag(preset.days)
                        }
                    }
                    .disabled(useCustomCycle)
                    .opacity(useCustomCycle ? 0.4 : 1)

                    Toggle("Custom Length", isOn: $useCustomCycle)

                    if useCustomCycle {
                        HStack {
                            TextField("e.g. 45", text: $customCycleDaysText)
                                .keyboardType(.numberPad)
                            Text("days").foregroundStyle(.secondary)
                        }
                    }

                    DatePicker("Cycle Start", selection: $plan.cycleStartDate, displayedComponents: .date)

                    if !dailyBudgetPreview.isEmpty {
                        HStack {
                            Text("Daily budget")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(dailyBudgetPreview)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.cyan)
                        }
                    }
                }

                Section {
                    HStack {
                        TextField("e.g. 2.4", text: $addUsageText)
                            .keyboardType(.decimalPad)
                        Text("GB").foregroundStyle(.secondary)
                        Button("Add") { applyManualUsage() }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .disabled((Double(addUsageText) ?? 0) <= 0)
                    }
                } header: {
                    Text("Add Usage")
                } footer: {
                    Text("Adds to this cycle's total — use for data used before the app was installed.")
                }

                Section("Notifications") {
                    Toggle("Daily 9am Summary", isOn: $dailyDigestEnabled)
                        .onChange(of: dailyDigestEnabled) { enabled in
                            if enabled {
                                NotificationManager.scheduleDailyDigest(plan: plan)
                            } else {
                                NotificationManager.cancelDailyDigest()
                            }
                        }
                }

                Section {
                    Button("Reset Current Cycle", role: .destructive) {
                        showResetConfirm = true
                    }
                } footer: {
                    Text("Saves current usage to history and starts a fresh cycle from today.")
                }

                if !pastCycles.isEmpty {
                    Section("History") {
                        ForEach(pastCycles) { cycle in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(cycle.startDate.formatted(date: .abbreviated, time: .omitted)) – \(cycle.endDate.formatted(date: .abbreviated, time: .omitted))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(String(format: "%.2f / %.0f GB", cycle.totalUsageGB, cycle.limitGB))
                                        .font(.subheadline.weight(.semibold))
                                }
                                Spacer()
                                Text(String(format: "%.0f%%", cycle.percentUsed * 100))
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(
                                        cycle.percentUsed >= 0.9 ? .red :
                                        cycle.percentUsed >= 0.75 ? .orange : .green
                                    )
                            }
                            .padding(.vertical, 2)
                        }
                        .onDelete { indexSet in
                            indexSet.map { pastCycles[$0] }.forEach { context.delete($0) }
                            try? context.save()
                        }
                    }
                }
            }
            .navigationTitle("Plan Settings")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { loadFromPlan() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { saveToPlan() }
                }
            }
            .confirmationDialog("Reset Cycle?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                Button("Reset Cycle", role: .destructive, action: resetCycle)
            } message: {
                Text("Usage will be saved to history and reset to zero.")
            }
        }
    }

    private func loadFromPlan() {
        if presetLimits.contains(plan.dataLimitGB) {
            selectedLimitGB = plan.dataLimitGB
        } else {
            useCustomLimit = true
            customLimitText = String(format: "%.1f", plan.dataLimitGB)
            selectedLimitGB = presetLimits.first ?? 10
        }
        if presetCycles.map(\.days).contains(plan.cycleLengthDays) {
            selectedCycleDays = plan.cycleLengthDays
        } else {
            useCustomCycle = true
            customCycleDaysText = "\(plan.cycleLengthDays)"
            selectedCycleDays = 30
        }
    }

    private func saveToPlan() {
        plan.dataLimitGB = resolvedLimitGB
        plan.cycleLengthDays = resolvedCycleDays
        try? context.save()
        SharedDataManager.write(plan: plan)
        dismiss()
    }

    private func applyManualUsage() {
        guard let gb = Double(addUsageText), gb > 0 else { return }
        plan.cycleUsageBytes += Int64(gb * 1_000_000_000)
        addUsageText = ""
        try? context.save()
        SharedDataManager.write(plan: plan)
    }

    private func resetCycle() {
        let cycle = PastCycle(
            startDate: plan.cycleStartDate,
            endDate: .now,
            totalUsageGB: plan.cycleUsageGB,
            limitGB: plan.dataLimitGB,
            planName: plan.name
        )
        context.insert(cycle)
        plan.cycleStartDate = .now
        plan.cycleUsageBytes = 0
        try? context.save()
        SharedDataManager.write(plan: plan)
    }
}
