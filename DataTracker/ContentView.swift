//
//  ContentView.swift
//  DataTracker
//
//  Created by Gerard Grundy on 24/5/2026.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Query private var plans: [DataPlan]
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if let plan = plans.first {
                HomeView(plan: plan)
                    .onChange(of: scenePhase) { newPhase in
                        if newPhase == .active {
                            CellularUsageMonitor.rolloverCycleIfNeeded(plan: plan, context: context)
                            CellularUsageMonitor.sample(plan: plan, context: context)
                            try? context.save()
                            if UserDefaults.standard.bool(forKey: "dailyDigestEnabled") {
                                NotificationManager.scheduleDailyDigest(plan: plan)
                            }
                        } else if newPhase == .background {
                            DataTrackerApp.scheduleBackgroundRefresh()
                        }
                    }
            } else {
                OnboardingView()
            }
        }
        .task {
            if ProcessInfo.processInfo.arguments.contains("-UITestScreenshots"),
               plans.isEmpty {
                seedDemoData()
            }
        }
    }

    private func seedDemoData() {
        let cal = Calendar.current
        let cycleStart = cal.date(byAdding: .day, value: -14, to: .now) ?? .now
        let plan = DataPlan(name: "Monthly Plan", dataLimitGB: 50, cycleLengthDays: 30, cycleStartDate: cycleStart)
        plan.cycleUsageBytes = Int64(22.4 * 1_000_000_000)
        plan.lastRawReceivedBytes = 200_000_000_000
        plan.lastRawSentBytes = 10_000_000_000
        plan.trackingStartDate = cycleStart
        context.insert(plan)

        let dailyUsage: [Double] = [1.2, 1.8, 1.5, 2.1, 1.3, 1.6, 1.9, 1.4, 1.7, 2.0, 1.1, 1.8, 1.6, 1.4]
        for (i, gb) in dailyUsage.enumerated() {
            let day = cal.date(byAdding: .day, value: -(13 - i), to: .now) ?? .now
            let record = DailyUsageRecord(date: day, usageGB: gb)
            context.insert(record)
        }
        try? context.save()
    }
}
