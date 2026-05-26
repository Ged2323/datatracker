import Foundation
import Darwin
import SwiftData

struct CellularUsageMonitor {

    /// Reads cumulative cellular bytes from the OS since last reboot.
    /// Deduplicates by interface name to avoid double-counting IPv4+IPv6 entries.
    static func currentRawBytes() -> (received: Int64, sent: Int64) {
        var received: Int64 = 0
        var sent: Int64 = 0

        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return (0, 0) }
        defer { freeifaddrs(ifaddr) }

        var seen = Set<String>()
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let iface = ptr {
            let name = String(cString: iface.pointee.ifa_name)
            if name.hasPrefix("pdp_ip") && !seen.contains(name) {
                seen.insert(name)
                if let data = iface.pointee.ifa_data {
                    let stats = data.assumingMemoryBound(to: if_data.self).pointee
                    received += Int64(stats.ifi_ibytes)
                    sent += Int64(stats.ifi_obytes)
                }
            }
            ptr = iface.pointee.ifa_next
        }
        return (received, sent)
    }

    /// Computes delta since last sample, accumulates into plan, persists + notifies.
    /// Pass context to also record daily usage for the chart.
    static func sample(plan: DataPlan, context: ModelContext? = nil) {
        let previousPercent = plan.percentUsed
        let raw = currentRawBytes()
        let totalRaw = raw.received + raw.sent
        let lastRaw = plan.lastRawReceivedBytes + plan.lastRawSentBytes

        // First sample ever — just establish baseline; don't dump all post-reboot bytes into usage.
        let isFirstSample = plan.lastRawReceivedBytes == 0 && plan.lastRawSentBytes == 0
        // If counter went backwards, device rebooted — treat new value as the full delta.
        let delta: Int64 = isFirstSample ? 0 : (totalRaw >= lastRaw ? totalRaw - lastRaw : totalRaw)

        let previousSampleDate = plan.lastSampleDate
        plan.cycleUsageBytes = max(0, plan.cycleUsageBytes + delta)
        plan.lastRawReceivedBytes = raw.received
        plan.lastRawSentBytes = raw.sent
        plan.lastSampleDate = .now

        if let ctx = context {
            let deltaGB = Double(delta) / 1_000_000_000
            saveDailyRecord(deltaGB: max(0, deltaGB), context: ctx, since: previousSampleDate)
        }

        SharedDataManager.write(plan: plan)
        NotificationManager.notifyIfThresholdCrossed(plan: plan, previousPercent: previousPercent)
        Task { await AppIconManager.update(for: plan) }
    }

    /// Checks if current cycle has expired and, if so, archives it and advances the start date.
    static func rolloverCycleIfNeeded(plan: DataPlan, context: ModelContext) {
        guard plan.isCycleExpired else { return }
        let cycle = PastCycle(
            startDate: plan.cycleStartDate,
            endDate: plan.cycleEndDate,
            totalUsageGB: plan.cycleUsageGB,
            limitGB: plan.dataLimitGB,
            planName: plan.name
        )
        context.insert(cycle)
        plan.cycleStartDate = plan.cycleEndDate
        plan.cycleUsageBytes = 0
        // lastRaw values intentionally preserved — delta tracking continues across rollover.
    }

    private static func saveDailyRecord(deltaGB: Double, context: ModelContext, since lastSampleDate: Date) {
        guard deltaGB > 0 else { return }
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let fromDay = cal.startOfDay(for: lastSampleDate)

        var days: [Date] = []
        var cursor = fromDay
        while cursor <= today {
            days.append(cursor)
            guard let next = cal.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        guard !days.isEmpty else { return }
        let perDayGB = deltaGB / Double(days.count)

        for day in days {
            let capturedDay = day
            var descriptor = FetchDescriptor<DailyUsageRecord>(
                predicate: #Predicate { $0.date == capturedDay }
            )
            descriptor.fetchLimit = 1
            if let existing = (try? context.fetch(descriptor))?.first {
                existing.usageGB += perDayGB
            } else {
                context.insert(DailyUsageRecord(date: capturedDay, usageGB: perDayGB))
            }
        }
    }
}
