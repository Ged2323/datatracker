import Foundation

struct WidgetSnapshot: Codable {
    var usageGB: Double
    var limitGB: Double
    var daysRemaining: Int
    var cycleEndDate: Date
    var planName: String
    var lastUpdated: Date
    var statusText: String
    var burnRateGB: Double

    var percentUsed: Double { guard limitGB > 0 else { return 0 }; return min(1.0, usageGB / limitGB) }
    var gbRemaining: Double { max(0, limitGB - usageGB) }

    // Custom decoder so old cached snapshots (missing new fields) still decode
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        usageGB      = try c.decode(Double.self, forKey: .usageGB)
        limitGB      = try c.decode(Double.self, forKey: .limitGB)
        daysRemaining = try c.decode(Int.self, forKey: .daysRemaining)
        cycleEndDate = try c.decode(Date.self, forKey: .cycleEndDate)
        planName     = try c.decode(String.self, forKey: .planName)
        lastUpdated  = try c.decode(Date.self, forKey: .lastUpdated)
        statusText   = (try? c.decode(String.self, forKey: .statusText)) ?? "On Track"
        burnRateGB   = (try? c.decode(Double.self, forKey: .burnRateGB)) ?? 0
    }

    init(usageGB: Double, limitGB: Double, daysRemaining: Int, cycleEndDate: Date,
         planName: String, lastUpdated: Date, statusText: String, burnRateGB: Double) {
        self.usageGB = usageGB; self.limitGB = limitGB; self.daysRemaining = daysRemaining
        self.cycleEndDate = cycleEndDate; self.planName = planName; self.lastUpdated = lastUpdated
        self.statusText = statusText; self.burnRateGB = burnRateGB
    }
}
