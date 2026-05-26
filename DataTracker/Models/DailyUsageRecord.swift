import Foundation
import SwiftData

@Model
final class DailyUsageRecord {
    var id: UUID
    var date: Date      // always stored as start-of-day
    var usageGB: Double

    init(date: Date, usageGB: Double) {
        self.id = UUID()
        self.date = Calendar.current.startOfDay(for: date)
        self.usageGB = usageGB
    }
}
