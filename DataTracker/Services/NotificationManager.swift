import UserNotifications

struct NotificationManager {

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func notifyIfThresholdCrossed(plan: DataPlan, previousPercent: Double) {
        let thresholds: [(id: String, percent: Double, title: String)] = [
            ("data-75", 0.75, "75% of Data Used"),
            ("data-90", 0.90, "90% of Data Used")
        ]
        for t in thresholds {
            guard previousPercent < t.percent, plan.percentUsed >= t.percent else { continue }
            let content = UNMutableNotificationContent()
            content.title = t.title
            content.body = String(format: "%.2f of %.0f GB used — %d days left.",
                                  plan.cycleUsageGB, plan.dataLimitGB, plan.daysRemaining)
            content.sound = .default
            let req = UNNotificationRequest(
                identifier: t.id, content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
            )
            UNUserNotificationCenter.current().add(req)
        }

        // Near run-out alert (once per 24h, when estimated run-out ≤ 3 days away)
        if let runOut = plan.estimatedRunOutDate {
            let days = Calendar.current.dateComponents([.day], from: .now, to: runOut).day ?? 99
            if days <= 3 {
                let lastFireKey = "last-runout-alert-date"
                let lastFire = UserDefaults.standard.object(forKey: lastFireKey) as? Date ?? .distantPast
                if Date.now.timeIntervalSince(lastFire) > 86_400 {
                    let content = UNMutableNotificationContent()
                    content.title = "Data Running Out"
                    content.body = String(format: "At current pace you'll run out in %d day%@. Consider slowing down.",
                                         days, days == 1 ? "" : "s")
                    content.sound = .default
                    let req = UNNotificationRequest(
                        identifier: "data-runout", content: content,
                        trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
                    )
                    UNUserNotificationCenter.current().add(req)
                    UserDefaults.standard.set(Date.now, forKey: lastFireKey)
                }
            }
        }
    }

    // Schedules (or replaces) a daily 9am digest with current plan data.
    static func scheduleDailyDigest(plan: DataPlan) {
        let content = UNMutableNotificationContent()
        content.title = "Daily Data Summary"
        content.body = String(format: "%.2f GB used · %.2f GB left · %d days remaining",
                              plan.cycleUsageGB,
                              max(0, plan.dataLimitGB - plan.cycleUsageGB),
                              plan.daysRemaining)
        content.sound = .default
        var dc = DateComponents(); dc.hour = 9; dc.minute = 0
        let req = UNNotificationRequest(
            identifier: "daily-digest", content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
        )
        UNUserNotificationCenter.current().add(req)
    }

    static func cancelDailyDigest() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["daily-digest"])
    }
}
