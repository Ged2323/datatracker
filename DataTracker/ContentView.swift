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
    }
}
