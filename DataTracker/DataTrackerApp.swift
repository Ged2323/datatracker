import SwiftUI
import SwiftData
import BackgroundTasks

@main
struct DataTrackerApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([DataPlan.self, PastCycle.self, DailyUsageRecord.self])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    init() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: "com.uplearned.DataTracker.refresh",
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else { return }
            DataTrackerApp.handleBackgroundRefresh(refreshTask)
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }

    static func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: "com.uplearned.DataTracker.refresh")
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handleBackgroundRefresh(_ task: BGAppRefreshTask) {
        scheduleBackgroundRefresh()

        let schema = Schema([DataPlan.self, PastCycle.self, DailyUsageRecord.self])
        guard let container = try? ModelContainer(for: schema),
              let plan = (try? ModelContext(container).fetch(FetchDescriptor<DataPlan>()))?.first else {
            task.setTaskCompleted(success: false)
            return
        }

        let context = ModelContext(container)
        CellularUsageMonitor.rolloverCycleIfNeeded(plan: plan, context: context)
        CellularUsageMonitor.sample(plan: plan, context: context)
        try? context.save()
        task.setTaskCompleted(success: true)
    }
}
