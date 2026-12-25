import Foundation
import Testing
import UserNotifications
@testable import Runner

struct RunnerTests {
  @Test func packagedPrivacyManifest() throws {
    let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
    let raw = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
    let manifest = try #require(raw as? [String: Any])
    #expect(manifest["NSPrivacyTracking"] as? Bool == false)
    let entries = try #require(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
    #expect(entries.contains {
      $0["NSPrivacyAccessedAPIType"] as? String == "NSPrivacyAccessedAPICategoryUserDefaults"
        && ($0["NSPrivacyAccessedAPITypeReasons"] as? [String])?.contains("CA92.1") == true
    })
  }

  @Test func punchActionsRequireExplicitMatchingSelection() {
    let id = "moyuyu.punch.in"
    let request = id + ".1"
    #expect(PunchAlerts.direction(id, category: id, request: request) == "in")
    #expect(PunchAlerts.direction(UNNotificationDefaultActionIdentifier, category: id, request: request) == nil)
    #expect(PunchAlerts.direction(id, category: "moyuyu.punch.out", request: request) == nil)
    #expect(PunchAlerts.direction(id, category: id, request: "other.1") == nil)
    let out = "moyuyu.punch.out"
    #expect(PunchAlerts.direction(out, category: out, request: out + ".7") == "out")
  }
}
