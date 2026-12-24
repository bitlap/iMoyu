import Foundation
import AppIntents

@MainActor
enum PunchInbox {
  static var signal: (() -> Void)?
  static var pending: String?
  static func submit(_ action: String) {
    pending = action
    signal?()
  }
  static func take() -> String? {
    defer { pending = nil }
    return pending
  }
}

@available(iOS 16.0, *)
struct CheckInIntent: AppIntent {
  static var title: LocalizedStringResource = "上班打卡"
  static var openAppWhenRun: Bool = true
  @MainActor func perform() async throws -> some IntentResult {
    PunchInbox.submit("in")
    return .result()
  }
}

@available(iOS 16.0, *)
struct CheckOutIntent: AppIntent {
  static var title: LocalizedStringResource = "下班打卡"
  static var openAppWhenRun: Bool = true
  @MainActor func perform() async throws -> some IntentResult {
    PunchInbox.submit("out")
    return .result()
  }
}

#if !PUNCH_WIDGET
@available(iOS 16.0, *)
struct PunchShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(intent: CheckInIntent(), phrases: ["用\(.applicationName)上班打卡"], shortTitle: "上班打卡", systemImageName: "sun.max.fill")
    AppShortcut(intent: CheckOutIntent(), phrases: ["用\(.applicationName)下班打卡"], shortTitle: "下班打卡", systemImageName: "moon.fill")
  }
}
#endif
