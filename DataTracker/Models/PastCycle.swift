import Foundation
import SwiftData

@Model
final class PastCycle {
    var id: UUID
    var startDate: Date
    var endDate: Date
    var totalUsageGB: Double
    var limitGB: Double
    var planName: String

    init(startDate: Date, endDate: Date, totalUsageGB: Double, limitGB: Double, planName: String) {
        self.id = UUID()
        self.startDate = startDate
        self.endDate = endDate
        self.totalUsageGB = totalUsageGB
        self.limitGB = limitGB
        self.planName = planName
    }

    var percentUsed: Double {
        guard limitGB > 0 else { return 0 }
        return min(1.0, totalUsageGB / limitGB)
    }
}
