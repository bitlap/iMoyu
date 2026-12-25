import UserNotifications
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = PunchAlerts.shared
    PunchAlerts.shared.registerActions()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}

final class PunchAlerts: NSObject, UNUserNotificationCenterDelegate {
  static let shared = PunchAlerts()
  private static let prefix = "moyuyu.punch."
  private var prefix: String { Self.prefix }

  static func direction(_ action: String, category: String, request: String) -> String? {
    guard action == category, request.hasPrefix(action + ".") else { return nil }
    switch action {
    case prefix + "in": return "in"
    case prefix + "out": return "out"
    default: return nil
    }
  }
  private let center = UNUserNotificationCenter.current()

  func registerActions() {
    let categories = ["in", "out"].map { direction in
      let action = UNNotificationAction(identifier: prefix + direction,
                                        title: direction == "in" ? "上班打卡" : "下班打卡",
                                        options: [.foreground, .authenticationRequired])
      return UNNotificationCategory(identifier: prefix + direction, actions: [action],
                                    intentIdentifiers: [], options: [])
    }
    center.setNotificationCategories(Set(categories))
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter,
                              didReceive response: UNNotificationResponse,
                              withCompletionHandler completion: @escaping () -> Void) {
    let request = response.notification.request
    guard let direction = Self.direction(response.actionIdentifier,
                                         category: request.content.categoryIdentifier,
                                         request: request.identifier) else {
      completion()
      return
    }
    Task { @MainActor in
      PunchInbox.submit(direction)
      completion()
    }
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter,
                              willPresent notification: UNNotification,
                              withCompletionHandler completion: @escaping (UNNotificationPresentationOptions) -> Void) {
    completion(notification.request.identifier.hasPrefix(prefix) ? [.banner, .list, .sound] : [])
  }

  func permission(prompt: Bool, reply: @escaping FlutterResult) {
    Task { @MainActor in
      let settings = await center.notificationSettings()
      switch settings.authorizationStatus {
      case .notDetermined:
        guard prompt else { reply("unknown"); return }
        do {
          let ok = try await center.requestAuthorization(options: [.alert, .sound])
          reply(ok ? "allowed" : "denied")
        } catch { reply("error") }
      case .authorized, .provisional, .ephemeral: reply("allowed")
      default: reply("denied")
      }
    }
  }

  func update(_ arguments: Any?, reply: @escaping FlutterResult) {
    guard let rows = arguments as? [[String: Any]], rows.count <= 14 else { reply("error"); return }
    var wanted = [String: UNNotificationRequest]()
    for row in rows {
      guard let key = row["id"] as? String,
            let day = row["weekday"] as? Int, (1...7).contains(day),
            let hour = row["hour"] as? Int, (0...23).contains(hour),
            let minute = row["minute"] as? Int, (0...59).contains(minute),
            let title = row["title"] as? String, let body = row["body"] as? String
      else { reply("error"); return }
      let content = UNMutableNotificationContent()
      content.categoryIdentifier = prefix + (key.hasPrefix("in.") ? "in" : "out")
      content.title = title
      content.body = body
      content.sound = .default
      var parts = DateComponents()
      parts.weekday = day
      parts.hour = hour
      parts.minute = minute
      parts.second = 0
      let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
      let id = prefix + key
      wanted[id] = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }
    Task { @MainActor in
      let pending = await center.pendingNotificationRequests().filter { $0.identifier.hasPrefix(prefix) }
      let settings = await center.notificationSettings()
      let allowed = [.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus)
      let obsolete = pending.map(\.identifier).filter { !allowed || wanted[$0] == nil }
      if !obsolete.isEmpty { center.removePendingNotificationRequests(withIdentifiers: obsolete) }
      guard wanted.isEmpty || allowed else { reply("denied"); return }
      do {
        for (id, request) in wanted {
          if let old = pending.first(where: { $0.identifier == id }),
             let a = old.trigger as? UNCalendarNotificationTrigger,
             let b = request.trigger as? UNCalendarNotificationTrigger,
             a.repeats, a.dateComponents == b.dateComponents,
             old.content.categoryIdentifier == request.content.categoryIdentifier,
             old.content.title == request.content.title, old.content.body == request.content.body { continue }
          try await center.add(request)
        }
        reply("ok")
      } catch { reply("error") }
    }
  }
}
