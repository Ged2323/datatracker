import Foundation
import SwiftData

@Model
final class DataPlan {
    var id: UUID
    var name: String
    var dataLimitGB: Double
    var cycleLengthDays: Int
    var cycleStartDate: Date
    var cycleUsageBytes: Int64
    var lastRawReceivedBytes: Int64
    var lastRawSentBytes: Int64
    var lastSampleDate: Date
    var initialCycleUsageGB: Double = 0.0
    var trackingStartDate: Date?

    init(name: String, dataLimitGB: Double, cycleLengthDays: Int, cycleStartDate: Date) {
        self.id = UUID()
        self.name = name
        self.dataLimitGB = dataLimitGB
        self.cycleLengthDays = cycleLengthDays
        self.cycleStartDate = cycleStartDate
        self.cycleUsageBytes = 0
        self.lastRawReceivedBytes = 0
        self.lastRawSentBytes = 0
        self.lastSampleDate = .now
        self.initialCycleUsageGB = 0.0
        self.trackingStartDate = nil
    }

    var cycleUsageGB: Double { Double(cycleUsageBytes) / 1_000_000_000 }

    var cycleEndDate: Date {
        Calendar.current.date(byAdding: .day, value: cycleLengthDays, to: cycleStartDate) ?? cycleStartDate
    }

    var daysRemaining: Int {
        max(0, Calendar.current.dateComponents([.day], from: .now, to: cycleEndDate).day ?? 0)
    }

    var percentUsed: Double {
        guard dataLimitGB > 0 else { return 0 }
        return min(1.0, cycleUsageGB / dataLimitGB)
    }

    var dailyBurnRateGB: Double {
        let trackedGB = max(0, cycleUsageGB - initialCycleUsageGB)
        guard trackedGB > 0 else { return 0 }
        let startDate = trackingStartDate ?? cycleStartDate
        let days = max(1, Calendar.current.dateComponents([.day], from: startDate, to: .now).day ?? 1)
        return trackedGB / Double(days)
    }

    var projectedTotalGB: Double {
        guard dailyBurnRateGB > 0 else { return cycleUsageGB }
        return cycleUsageGB + dailyBurnRateGB * Double(daysRemaining)
    }

    var remainingDailyBudgetGB: Double {
        guard daysRemaining > 0 else { return 0 }
        return max(0, dataLimitGB - cycleUsageGB) / Double(daysRemaining)
    }

    // Non-nil only when burn rate exceeds remaining budget (will run out early)
    var estimatedRunOutDate: Date? {
        guard dailyBurnRateGB > 0, dailyBurnRateGB > remainingDailyBudgetGB else { return nil }
        let gbLeft = max(0, dataLimitGB - cycleUsageGB)
        let daysUntilEmpty = gbLeft / dailyBurnRateGB
        return Calendar.current.date(byAdding: .day, value: max(0, Int(daysUntilEmpty)), to: .now)
    }

    var isCycleExpired: Bool { Date.now >= cycleEndDate }
}
