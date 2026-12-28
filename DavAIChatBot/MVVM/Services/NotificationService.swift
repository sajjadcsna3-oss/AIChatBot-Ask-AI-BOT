import Foundation
import UserNotifications
import AppKit

enum NotificationService {
    private static let reminderID = "morning-reminder"

    static func permissionGranted() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }

    static func permissionDenied() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .denied
    }

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func openNotificationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }

    static func updateMorningReminder(enabled: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [reminderID])
        guard enabled else { return }
        let content = UNMutableNotificationContent()
        content.title = "Your AI assistant is ready"
        content.body = "Start a chat, scan a coin, or read a PDF."
        content.sound = .default
        var time = DateComponents()
        time.hour = 7
        time.minute = 30
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        center.add(UNNotificationRequest(identifier: reminderID, content: content, trigger: trigger)) { error in
            if let error { NSLog("Could not schedule morning reminder: %@", error.localizedDescription) }
        }
    }
}
