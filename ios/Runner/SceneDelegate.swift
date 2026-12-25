import HealthKit
import Flutter
import UIKit
import Photos
import CoreLocation

class SceneDelegate: FlutterSceneDelegate {
  private let diaryQueue = DispatchQueue(label:"org.bitlap.moyuyu.diary")
  private let sleepReader = SleepReader()
  private let city = CityLookup()
  private var channel: FlutterMethodChannel?
  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
                      options connectionOptions: UIScene.ConnectionOptions) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    guard let controller = window?.rootViewController as? FlutterViewController else { return }
    let bridge = FlutterMethodChannel(name: "moyu/poster", binaryMessenger: controller.binaryMessenger)
    channel = bridge
    PunchInbox.signal = { [weak bridge] in bridge?.invokeMethod("punchReady", arguments:nil) }
    bridge.setMethodCallHandler { [weak controller, weak self] call, result in
      switch call.method {
      case "sleepEnabled", "setSleep", "readSleep":
        self?.sleepReader.handle(call, result)
        return
      #if IMOYU_SCREEN_TIME
      case "screen":
        NativeTools.screen(call, controller, result)
        return
      #endif
      case "pickPlace":
        PlacePicker.present(controller, call.arguments, result)
        return
      case "maps":
        NativeTools.maps(call, result)
        return
      case "authorizeNotifications", "notificationStatus":
        PunchAlerts.shared.permission(prompt: call.method == "authorizeNotifications", reply: result)
        return
      case "scheduleReminders":
        PunchAlerts.shared.update(call.arguments, reply: result)
        return
      case "appInfo":
        let bundle = Bundle.main
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        result(["bundle": bundle.bundleIdentifier ?? "", "version": "\(version) (\(build))",
                "region": Locale.current.regionCode ?? "CN"])
        return
      case "feedbackMail":
        guard let email = call.arguments as? String else { result(false); return }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        var compose = URLComponents()
        compose.scheme = "mailto"
        compose.path = email
        compose.queryItems = [URLQueryItem(name: "subject", value: "摸鱼鱼 \(version) · 意见反馈")]
        guard let mail = compose.url else { result(false); return }
        UIApplication.shared.open(mail, options: [:]) { result($0) }
        return
      case "writeReview":
        guard let number = call.arguments as? String, let id = UInt64(number), id > 0,
              let url = URL(string: "https://apps.apple.com/app/id\(id)?action=write-review")
        else { result(false); return }
        UIApplication.shared.open(url, options: [:]) { result($0) }
        return
      case "appSettings", "notificationSettings", "locationSettings":
        if let url = URL(string: UIApplication.openSettingsURLString) {
          UIApplication.shared.open(url, options: [:]) { result($0) }
        } else { result(false) }
        return
      case "city":
        self?.city.lookup(result)
        return
      case "loadRoutine", "storeRoutine":
        do {
          let fm = FileManager.default
          let root = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
          var folder = root.appendingPathComponent("LocalRoutine", isDirectory: true)
          try fm.createDirectory(at: folder, withIntermediateDirectories: true)
          var flags = URLResourceValues()
          flags.isExcludedFromBackup = true
          try folder.setResourceValues(flags)
          let file = folder.appendingPathComponent("routine.json")
          if call.method == "loadRoutine" {
            if fm.fileExists(atPath: file.path) {
              result(try String(contentsOf: file, encoding: .utf8))
            } else { result(nil) }
          } else if let text = call.arguments as? String {
            try Data(text.utf8).write(to: file, options: [.atomic, .completeFileProtection])
            result(true)
          } else { result(false) }
        } catch {
          result(FlutterError(code: "routine", message: "无法读写本机设置", details: nil))
        }
        return
      case "takePunch":
        result(PunchInbox.take())
        return
      case "loadShifts", "storeShifts", "upsertDay":
        guard let self else {result(nil);return}
        self.diaryQueue.async {
          do {
            let fm = FileManager.default
            var dir = try fm.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true).appendingPathComponent("Diary",isDirectory:true)
            try fm.createDirectory(at:dir,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.complete])
            var flags = URLResourceValues()
            flags.isExcludedFromBackup = true
            try dir.setResourceValues(flags)
            let db = try DiaryDB(at:dir.appendingPathComponent("journal.sqlite"))
            if call.method == "loadShifts" {
              let raw = try db.load()
              DispatchQueue.main.async {result(raw)}
            } else {
              guard let text = call.arguments as? String else {throw DiaryDB.Failure.archive}
              try db.save(text,replaceAll: call.method == "storeShifts")
              DispatchQueue.main.async {result(true)}
            }
          } catch {
            DispatchQueue.main.async {result(FlutterError(code:"archive",message:"本机日记操作失败",details:nil))}
          }
        }
        return
      case "exportDiary":
        guard let controller, let json = call.arguments as? String else {result(false);return}
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("摸鱼鱼-日记-\(UUID().uuidString).json")
        do {try Data(json.utf8).write(to:file,options:[.atomic,.completeFileProtection])}
        catch {result(false);return}
        let panel = UIActivityViewController(activityItems:[file],applicationActivities:nil)
        panel.popoverPresentationController?.sourceView = controller.view
        panel.popoverPresentationController?.sourceRect = CGRect(x:controller.view.bounds.midX,y:controller.view.bounds.midY,width:1,height:1)
        panel.completionWithItemsHandler = { _,done,_,_ in try? FileManager.default.removeItem(at:file);result(done) }
        controller.present(panel,animated:true)
        return
      default: break
      }
      if call.method == "wechat" {
        UIApplication.shared.open(URL(string: "weixin://")!, options: [:]) { result($0) }
        return
      }
      guard let bytes = call.arguments as? FlutterStandardTypedData,
            let image = UIImage(data: bytes.data), let controller else {
        result(FlutterError(code: "invalid", message: "图片读取失败", details: nil))
        return
      }
      switch call.method {
      case "save":
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
          guard status == .authorized || status == .limited else {
            DispatchQueue.main.async { result(false) }
            return
          }
          PHPhotoLibrary.shared().performChanges({
            PHAssetCreationRequest.forAsset().addResource(with: .photo, data: bytes.data, options: nil)
          }) { ok, _ in DispatchQueue.main.async { result(ok) } }
        }
      case "share":
        let sheet = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = controller.view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: controller.view.bounds.midX, y: controller.view.bounds.maxY - 80, width: 1, height: 1)
        sheet.completionWithItemsHandler = { _, done, _, _ in result(done) }
        controller.present(sheet, animated: true)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }
}

private final class CityLookup: NSObject, CLLocationManagerDelegate {
  private lazy var manager = CLLocationManager()
  private var callback: FlutterResult?
  private var timer: Timer?
  private var geocoder: CLGeocoder?
  private var requesting = false
  func lookup(_ completion: @escaping FlutterResult) {
    guard callback == nil else { completion(nil); return }
    callback = completion
    manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
    manager.delegate = self
    if manager.authorizationStatus == .notDetermined {
      manager.requestWhenInUseAuthorization()
    } else { locationManagerDidChangeAuthorization(manager) }
  }
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    guard callback != nil, !requesting else { return }
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse:
      requesting = true
      // Start the timeout after the user has decided on location access.
      timer = Timer.scheduledTimer(withTimeInterval: 25, repeats: false) { [weak self] _ in self?.finish(nil) }
      manager.requestLocation()
    case .notDetermined: break
    default: finish(FlutterError(code: "denied", message: "Location unavailable", details: nil))
    }
  }
  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard callback != nil, let location = locations.last else { return }
    let lookup = CLGeocoder()
    geocoder = lookup
    lookup.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "zh_CN")) { [weak self, weak lookup] places, _ in
      guard let self, let lookup, lookup === self.geocoder else { return }
      let place = places?.first
      self.finish(place?.locality ?? place?.subAdministrativeArea)
    }
  }
  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { finish(nil) }
  private func finish(_ value: Any?) {
    timer?.invalidate()
    manager.stopUpdatingLocation()
    let previous = geocoder
    geocoder = nil
    previous?.cancelGeocode()
    requesting = false
    let done = callback
    callback = nil
    done?(value)
  }
}

private final class SleepReader {
  private let key = "imoyu.sleepEnabled"
  private lazy var store = HKHealthStore()

  func handle(_ call: FlutterMethodCall, _ reply: @escaping FlutterResult) {
    let defaults = UserDefaults.standard
    let enabled = defaults.bool(forKey: key)
    if call.method == "sleepEnabled" { reply(enabled); return }
    if call.method == "setSleep", call.arguments as? Bool == false {
      defaults.set(false, forKey: key)
      reply(false)
      return
    }
    if call.method == "readSleep" && !enabled { reply(nil); return }
    guard HKHealthStore.isHealthDataAvailable(),
          let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
      reply(FlutterError(code: "unsupported", message: "此设备无法使用健康数据", details: nil))
      return
    }
    if call.method == "setSleep" {
      store.requestAuthorization(toShare: [], read: [type]) { finished, _ in
        DispatchQueue.main.async {
          // A completed request does not imply read permission.
          defaults.set(finished, forKey: self.key)
          reply(finished)
        }
      }
      return
    }
    guard let range = call.arguments as? [Int64], range.count == 2 else {
      reply(nil); return
    }
    let from = Date(timeIntervalSince1970: Double(range[0]) / 1000)
    let to = min(Date(), Date(timeIntervalSince1970: Double(range[1]) / 1000))
    guard from < to else { reply([]); return }
    let predicate = HKQuery.predicateForSamples(withStart: from, end: to)
    store.execute(HKSampleQuery(sampleType: type, predicate: predicate,
                                limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, error in
      let rows = (samples as? [HKCategorySample] ?? []).compactMap { sample -> [Int64]? in
        if #available(iOS 16, *) {
          guard let value = HKCategoryValueSleepAnalysis(rawValue: sample.value),
                HKCategoryValueSleepAnalysis.allAsleepValues.contains(value) else { return nil }
        } else if sample.value != HKCategoryValueSleepAnalysis.asleep.rawValue { return nil }
        guard sample.endDate <= to else { return nil }
        return [Int64(sample.startDate.timeIntervalSince1970 * 1000),
                Int64(sample.endDate.timeIntervalSince1970 * 1000)]
      }
      DispatchQueue.main.async {
        if !defaults.bool(forKey: self.key) { reply(nil) }
        else if error != nil { reply(FlutterError(code: "health", message: "暂时无法读取睡眠", details: nil)) }
        else { reply(rows) }
      }
    })
  }
}
