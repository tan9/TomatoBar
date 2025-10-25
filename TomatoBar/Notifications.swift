import UserNotifications
import AppKit

enum TBNotification {
    enum Category: String {
        case restStarted, restFinished
    }

    enum Action: String {
        case skipRest
    }
}

typealias TBNotificationHandler = (TBNotification.Action) -> Void

class TBNotificationCenter: NSObject, UNUserNotificationCenterDelegate {
    private var center = UNUserNotificationCenter.current()
    private var handler: TBNotificationHandler?

    override init() {
        super.init()

        center.requestAuthorization(
            options: [.alert]
        ) { granted, error in
            if let error = error {
                print("Error requesting notification authorization: \(error)")
            } else if !granted {
                print("Notification authorization denied by user")
                self.logAuthorizationStatus()
            } else {
                print("Notification authorization granted")
            }
        }

        center.delegate = self

        let actionSkipRest = UNNotificationAction(
            identifier: TBNotification.Action.skipRest.rawValue,
            title: NSLocalizedString("TBTimer.onRestStart.skip.title", comment: "Skip"),
            options: []
        )
        let restStartedCategory = UNNotificationCategory(
            identifier: TBNotification.Category.restStarted.rawValue,
            actions: [actionSkipRest],
            intentIdentifiers: []
        )
        let restFinishedCategory = UNNotificationCategory(
            identifier: TBNotification.Category.restFinished.rawValue,
            actions: [],
            intentIdentifiers: []
        )

        center.setNotificationCategories([
            restStartedCategory,
            restFinishedCategory,
        ])
    }

    func setActionHandler(handler: @escaping TBNotificationHandler) {
        self.handler = handler
    }

    func userNotificationCenter(_: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler _: @escaping () -> Void)
    {
        if handler != nil {
            if let action = TBNotification.Action(rawValue: response.actionIdentifier) {
                handler!(action)
            }
        }
    }

    func send(title: String, body: String, category: TBNotification.Category) {
        // Check authorization status before sending
        checkAuthorizationStatus { [weak self] status in
            guard let self = self else { return }

            switch status {
            case .authorized, .provisional, .ephemeral:
                // Authorized, proceed with sending notification
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = body
                content.categoryIdentifier = category.rawValue
                let request = UNNotificationRequest(
                    identifier: UUID().uuidString,
                    content: content,
                    trigger: nil
                )
                self.center.add(request) { error in
                    if let error = error {
                        print("Error adding notification: \(error)")
                    }
                }
            case .denied:
                print("Cannot send notification: Authorization denied")
                print("Please enable notifications in System Settings > Notifications > TomatoBar")
            case .notDetermined:
                print("Cannot send notification: Authorization not determined")
                print("Please restart the app to request notification permission")
            @unknown default:
                print("Cannot send notification: Unknown authorization status")
            }
        }
    }

    // MARK: - Authorization Management

    func checkAuthorizationStatus(completion: @escaping (UNAuthorizationStatus) -> Void) {
        center.getNotificationSettings { settings in
            completion(settings.authorizationStatus)
        }
    }

    func logAuthorizationStatus() {
        checkAuthorizationStatus { status in
            switch status {
            case .notDetermined:
                print("Notification authorization: Not determined")
            case .denied:
                print("Notification authorization: Denied - Please enable notifications in System Settings > Notifications > TomatoBar")
            case .authorized:
                print("Notification authorization: Authorized")
            case .provisional:
                print("Notification authorization: Provisional")
            case .ephemeral:
                print("Notification authorization: Ephemeral")
            @unknown default:
                print("Notification authorization: Unknown status")
            }
        }
    }

    func openSystemNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.notifications") {
            NSWorkspace.shared.open(url)
        }
    }

    func requestAuthorizationIfNeeded(completion: @escaping (Bool) -> Void) {
        checkAuthorizationStatus { [weak self] status in
            guard let self = self else {
                completion(false)
                return
            }

            switch status {
            case .notDetermined:
                self.center.requestAuthorization(options: [.alert]) { granted, error in
                    if let error = error {
                        print("Error requesting notification authorization: \(error)")
                        completion(false)
                    } else {
                        completion(granted)
                    }
                }
            case .authorized, .provisional, .ephemeral:
                completion(true)
            case .denied:
                print("Notifications are disabled. Please enable them in System Settings.")
                completion(false)
            @unknown default:
                completion(false)
            }
        }
    }
}
