import Foundation
import UserNotifications

/// Lazy-permission notifications for batch completion. We never ask on launch —
/// only when we're about to post the first notification, so the OS prompt arrives
/// in context (right after a successful extraction).
@MainActor
final class Notifications {
    static let shared = Notifications()

    private var didRequestAuth = false

    func notifyBatchDone(extracted: Int, failed: Int, sampleName: String?) {
        Task { @MainActor in
            let granted = await ensureAuthorization()
            guard granted else { return }

            let content = UNMutableNotificationContent()
            content.title = "Splay"
            content.body = bodyText(extracted: extracted, failed: failed, sampleName: sampleName)
            content.sound = .default

            let request = UNNotificationRequest(
                identifier: UUID().uuidString,
                content: content,
                trigger: nil
            )
            try? await UNUserNotificationCenter.current().add(request)
        }
    }

    private func ensureAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            didRequestAuth = true
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        @unknown default:
            return false
        }
    }

    private func bodyText(extracted: Int, failed: Int, sampleName: String?) -> String {
        if extracted == 1, failed == 0, let name = sampleName {
            return "Extracted \(name)"
        }
        if failed == 0 {
            return "Extracted \(extracted) archives"
        }
        if extracted == 0 {
            return "\(failed) extraction\(failed == 1 ? "" : "s") failed"
        }
        return "Extracted \(extracted) · \(failed) failed"
    }
}
