import Foundation
import WidgetKit

struct SharedDataManager {
    static let appGroupID = "group.com.uplearned.DataTracker"
    private static let snapshotKey = "widgetSnapshot"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: appGroupID)
    }

    static func write(plan: DataPlan) {
        let statusText: String
        if plan.dailyBurnRateGB == 0 {
            statusText = "No Data Yet"
        } else if plan.dailyBurnRateGB > plan.remainingDailyBudgetGB * 1.5 {
            statusText = "Critical"
        } else if plan.dailyBurnRateGB > plan.remainingDailyBudgetGB {
            statusText = "Over Pace"
        } else {
            statusText = "On Track"
        }

        let snapshot = WidgetSnapshot(
            usageGB: plan.cycleUsageGB,
            limitGB: plan.dataLimitGB,
            daysRemaining: plan.daysRemaining,
            cycleEndDate: plan.cycleEndDate,
            planName: plan.name,
            lastUpdated: .now,
            statusText: statusText,
            burnRateGB: plan.dailyBurnRateGB
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults?.set(data, forKey: snapshotKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func read() -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}
