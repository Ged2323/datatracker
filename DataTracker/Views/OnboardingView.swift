import SwiftUI
import SwiftData

struct OnboardingView: View {
    @Environment(\.modelContext) private var context

    @State private var planName = ""
    @State private var dataLimitGB: Double = 10
    @State private var useCustomLimit = false
    @State private var customLimitText = ""
    @State private var cycleLengthDays: Int = 30
    @State private var useCustomCycle = false
    @State private var customCycleDaysText = ""
    @State private var cycleStartDate: Date = .now
    @State private var currentUsageText = ""

    private let presetLimits: [Double] = [1, 3, 5, 10, 15, 20, 25, 50]
    private let presetCycles: [(label: String, days: Int)] = [
        ("7 days", 7), ("14 days", 14), ("28 days", 28), ("30 days", 30),
        ("60 days", 60), ("90 days", 90), ("180 days", 180), ("1 year", 365)
    ]

    private var resolvedLimitGB: Double {
        useCustomLimit ? (Double(customLimitText) ?? dataLimitGB) : dataLimitGB
    }

    private var resolvedCycleDays: Int {
        useCustomCycle ? (Int(customCycleDaysText) ?? cycleLengthDays) : cycleLengthDays
    }

    private var canSave: Bool {
        !planName.trimmingCharacters(in: .whitespaces).isEmpty &&
        resolvedLimitGB > 0 &&
        resolvedCycleDays > 0
    }

    private var dailyBudgetPreview: String {
        guard resolvedCycleDays > 0, resolvedLimitGB > 0 else { return "" }
        let daily = resolvedLimitGB / Double(resolvedCycleDays)
        if daily < 0.001 { return String(format: "= %.4f GB per day", daily) }
        if daily < 0.01  { return String(format: "= %.3f GB per day", daily) }
        if daily < 0.1   { return String(format: "= %.2f GB per day", daily) }
        return String(format: "= %.1f GB per day", daily)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Plan Name") {
                    TextField("e.g. Telstra 15GB", text: $planName)
                        .autocorrectionDisabled()
                }

                Section("Data Limit") {
                    Picker("Limit", selection: $dataLimitGB) {
                        ForEach(presetLimits, id: \.self) { limit in
                            Text("\(Int(limit)) GB").tag(limit)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(height: 120)
                    .disabled(useCustomLimit)
                    .opacity(useCustomLimit ? 0.4 : 1)

                    Toggle("Custom Amount", isOn: $useCustomLimit)

                    if useCustomLimit {
                        HStack {
                            TextField("e.g. 12.5", text: $customLimitText)
                                .keyboardType(.decimalPad)
                            Text("GB")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Cycle Length") {
                    Picker("Cycle", selection: $cycleLengthDays) {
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
                            Text("days")
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !dailyBudgetPreview.isEmpty {
                        Text(dailyBudgetPreview)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.cyan)
                    }
                }

                Section("Cycle Start Date") {
                    DatePicker(
                        "Start Date",
                        selection: $cycleStartDate,
                        displayedComponents: .date
                    )
                }

                Section {
                    HStack {
                        TextField("0.0", text: $currentUsageText)
                            .keyboardType(.decimalPad)
                        Text("GB used so far")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Current Usage (Optional)")
                } footer: {
                    Text("Total data used since your billing date started. Check your carrier's app. Leave blank to start from zero.")
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button("Start Tracking") {
                        savePlan()
                    }
                    .frame(maxWidth: .infinity)
                    .disabled(!canSave)
                }
            }
            .navigationTitle("Set Up Your Plan")
        }
    }

    private func savePlan() {
        let plan = DataPlan(
            name: planName.trimmingCharacters(in: .whitespaces),
            dataLimitGB: resolvedLimitGB,
            cycleLengthDays: resolvedCycleDays,
            cycleStartDate: cycleStartDate
        )
        if let gb = Double(currentUsageText), gb > 0 {
            plan.cycleUsageBytes = Int64(gb * 1_000_000_000)
            plan.initialCycleUsageGB = gb
            plan.trackingStartDate = .now
        }
        context.insert(plan)
        NotificationManager.requestPermission()
        CellularUsageMonitor.sample(plan: plan, context: context)
        try? context.save()
    }
}
