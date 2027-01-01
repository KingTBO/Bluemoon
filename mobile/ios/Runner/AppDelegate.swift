import ActivityKit
import AudioToolbox
import CoreLocation
import CoreMotion
import Flutter
import Security
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    LiveFast.registerBackground() // the running fast's Live Activity, refreshed in the background
    // the phone-made notifications (lib/native/notify.dart, flutter_local_notifications) and Cheers (firebase_messaging)
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    // Start and End tapped on 轻伴's medium widget (ios/LightlyLive/WidgetIntents.swift): the system runs them here
    if #available(iOS 17.0, *) {
      WidgetCommands.handler = { op, at in await HomeWidgetsBridge.command(op, at: at) }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    OneTapSkin.install() // 轻伴's one-tap sign-in sheet in the app's own look; does nothing in Bluemoon
    if let r = engineBridge.pluginRegistry.registrar(forPlugin: "LightlyNative") {
      LightlyNative.register(with: r)
      // the compass and gyroscope for the Qibla in Ramadan mode (lib/native/compass.dart)
      CompassBridge.register(with: r)
      // how the phone leans, for the depth round 轻伴's fasting moon (lib/native/tilt.dart); nobody listens in Bluemoon
      TiltBridge.register(with: r)
      // the app's own sounds (lib/native/sounds.dart, docs/sounds.md)
      SoundPlayer.register(with: r)
      // Apple's own Liquid Glass material (kept for any glass surface the app may still want)
      r.register(GlassFactory(), withId: "lightly/glass")
      // Apple's own tab bar on iOS 26 and later: the real Liquid Glass bar, with the lens that lifts and slides under a finger
      r.register(TabBarFactory(messenger: r.messenger()), withId: "lightly/tabbar")
    }
    if let r = engineBridge.pluginRegistry.registrar(forPlugin: "LiveFast") {
      LiveFast.register(with: r)
    }
    if let r = engineBridge.pluginRegistry.registrar(forPlugin: "ApnsBridge") {
      ApnsBridge.register(with: r)
    }
    if let r = engineBridge.pluginRegistry.registrar(forPlugin: "HomeWidgetsBridge") {
      HomeWidgetsBridge.register(with: r)
    }
    // 轻伴's 断食时挡外卖 (TakeoutShield.swift); answers only in 轻伴
    if let r = engineBridge.pluginRegistry.registrar(forPlugin: "TakeoutShieldBridge") {
      TakeoutShieldBridge.register(with: r)
    }
  }
}

/// The Home Screen and Lock Screen widgets (lib/native/home_widgets.dart, ios/LightlyLive/HomeWidgets.swift): the app
/// hands over what Today knows as a small JSON snapshot, kept in a keychain item that the app and its widget extension
/// share (the access group "app.fasting.widgets" in both entitlements; there is no App Group). The item is filed under
/// the app's own id, so Bluemoon's and 轻伴's widgets on one phone never read each other's (the one reader across is the
/// tester's switch in Bluemoon, "other"), readable after the first unlock (the
/// widgets redraw on a locked phone) and never backed up or moved to another phone. Then the widgets redraw.
///
/// Start and End tapped on the widget come back the other way (`command`, since 0.233.0): each tap is kept on the phone
/// with its time, the snapshot is changed at once so the widget shows it, and Dart is asked to apply it
/// (HomeWidgets.apply). A tap Dart has not answered stays kept, and Dart takes it ("pending") when it starts.
final class HomeWidgetsBridge: NSObject, FlutterPlugin {
  static let service = "app.fasting.widgets"
  static let queueKey = "bluemoon:widgetTaps"
  private static var channel: FlutterMethodChannel?

  static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "app.fasting/widgets", binaryMessenger: registrar.messenger())
    channel = ch
    registrar.addMethodCallDelegate(HomeWidgetsBridge(), channel: ch)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "state":
      guard let json = call.arguments as? String, let data = json.data(using: .utf8) else {
        result(FlutterMethodNotImplemented)
        return
      }
      let ok = HomeWidgetsBridge.save(data)
      WidgetCenter.shared.reloadTimelines(ofKind: "HomeWidget")
      // 轻伴's takeout shield follows the fast (TakeoutShield.swift): on while one runs, off when it ends
      if #available(iOS 16.0, *) { TakeoutShield.follow((try? JSONSerialization.jsonObject(with: data)) as? [String: Any]) }
      result(ok)
    case "group":
      // the group's widget (lib/native/group_widget.dart): its own item beside the fast's, "" = nothing to show
      guard let json = call.arguments as? String, let data = json.data(using: .utf8) else {
        result(FlutterMethodNotImplemented)
        return
      }
      let ok = HomeWidgetsBridge.save(data, item: ".group")
      WidgetCenter.shared.reloadTimelines(ofKind: "GroupWidget")
      result(ok)
    case "other":
      // the test page's switch "Follow 轻伴's fast" (lib/native/follow.dart): Bluemoon reads the fast 轻伴 keeps for its
      // widgets on this phone. Read only, and only this way round: 轻伴 gets nothing back
      result(HomeWidgetsBridge.readChina())
    case "groupOn":
      // whether a group widget is on the Home Screen: the app reads the group for it only then
      WidgetCenter.shared.getCurrentConfigurations { r in
        var on = false
        if case .success(let list) = r { on = list.contains { $0.kind == "GroupWidget" } }
        DispatchQueue.main.async { result(on) }
      }
    case "pending":
      // taps Dart never answered: handed over once, oldest first
      let q = (UserDefaults.standard.array(forKey: HomeWidgetsBridge.queueKey) ?? []) + WidgetSnapshot.takeTaps()
      UserDefaults.standard.removeObject(forKey: HomeWidgetsBridge.queueKey)
      result(q)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// A Start ("start") or End ("end") tapped on the widget at `at`.
  static func command(_ op: String, at: Date) async {
    let tap: [String: Any] = ["op": op, "at": Int64(at.timeIntervalSince1970 * 1000)]
    await MainActor.run {
      var q = UserDefaults.standard.array(forKey: queueKey) ?? []
      q.append(tap)
      UserDefaults.standard.set(q, forKey: queueKey)
      WidgetSnapshot.patchStored(op, at: at)
      WidgetCenter.shared.reloadTimelines(ofKind: "HomeWidget")
      if #available(iOS 16.0, *) { TakeoutShield.followStored() }
    }
    // Dart may still be starting (the app was opened in the background for this tap): ask for a few seconds
    for _ in 0..<12 {
      if await deliver(tap) {
        await MainActor.run {
          let q = (UserDefaults.standard.array(forKey: queueKey) ?? []).filter { e in
            guard let d = e as? [String: Any] else { return true }
            return !((d["op"] as? String) == op && (d["at"] as? NSNumber)?.int64Value == tap["at"] as? Int64)
          }
          UserDefaults.standard.set(q, forKey: queueKey)
        }
        // a started fast's Live Activity may only begin while this intent runs (the app is in the background): give Dart's
        // LiveFast a moment to ask for it before the intent ends
        if op == "start", #available(iOS 16.2, *), ActivityAuthorizationInfo().areActivitiesEnabled {
          for _ in 0..<8 {
            if Activity<LightlyFastAttributes>.activities.contains(where: { abs($0.attributes.start.timeIntervalSince(at)) < 1.5 }) { break }
            try? await Task.sleep(nanoseconds: 300_000_000)
          }
        }
        return
      }
      try? await Task.sleep(nanoseconds: 500_000_000)
    }
  }

  /// Hands one tap to Dart; true once Dart has answered (whether or not it could apply it).
  private static func deliver(_ tap: [String: Any]) async -> Bool {
    await withCheckedContinuation { (k: CheckedContinuation<Bool, Never>) in
      DispatchQueue.main.async {
        guard let ch = channel else { k.resume(returning: false); return }
        ch.invokeMethod("command", arguments: tap) { r in
          k.resume(returning: r is Bool)
        }
      }
    }
  }

  /// The team's prefix comes from Info.plist (AppIdentifierPrefix, filled in when the app is signed).
  static var group: String? {
    guard let p = Bundle.main.object(forInfoDictionaryKey: "AppIdentifierPrefix") as? String, !p.isEmpty, !p.hasPrefix("$(") else { return nil }
    return p + service
  }

  /// 轻伴's snapshot, for Bluemoon on the same phone; nil in 轻伴, or where 轻伴 has never run.
  static func readChina() -> String? {
    guard let group, let id = Bundle.main.bundleIdentifier, !id.hasSuffix(".cn") else { return nil }
    let q: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: id + ".cn",
      kSecAttrAccessGroup as String: group,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
    return String(data: d, encoding: .utf8)
  }

  @discardableResult static func save(_ data: Data, item: String = "") -> Bool {
    guard let group, let id = Bundle.main.bundleIdentifier else { return false }
    let q: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: id + item,
      kSecAttrAccessGroup as String: group,
    ]
    let set: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    let st = SecItemUpdate(q as CFDictionary, set as CFDictionary)
    if st == errSecSuccess { return true }
    if st != errSecItemNotFound { SecItemDelete(q as CFDictionary) }
    return SecItemAdd(q.merging(set) { $1 } as CFDictionary, nil) == errSecSuccess
  }
}

/// 轻伴's Cheer notifications without Firebase (lib/native/push_apns.dart, 0.181.0): Apple's own push service. The app
/// asks for permission, registers with Apple and hands its device token to Dart, which saves it on our China server; the
/// server sends each Cheer to Apple itself. Only the China edition (bundle id ending in .cn) uses it: in Bluemoon,
/// firebase_messaging does all of this, so this bridge stays out of its way.
final class ApnsBridge: NSObject, FlutterPlugin {
  static let shared = ApnsBridge()
  private var channel: FlutterMethodChannel?
  private var token: String?
  private var pending: [String: Any]? // a Cheer tapped while the app was closed, until Dart asks for it
  private let on = Bundle.main.bundleIdentifier?.hasSuffix(".cn") ?? false

  static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "app.fasting/apns", binaryMessenger: registrar.messenger())
    shared.channel = ch
    registrar.addMethodCallDelegate(shared, channel: ch)
    registrar.addApplicationDelegate(shared)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "init":
      // Apple asks apps to register at every launch; it only works once notifications are allowed
      status { s in
        if s == "granted" { DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() } }
        result(nil)
      }
    case "permission":
      status { result($0) }
    case "ask":
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in
        self.status { s in
          if s == "granted" { DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() } }
          result(s)
        }
      }
    case "token":
      result(token)
    case "initial":
      result(pending)
      pending = nil
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func status(_ done: @escaping (String) -> Void) {
    UNUserNotificationCenter.current().getNotificationSettings { st in
      let s: String
      switch st.authorizationStatus {
      case .authorized, .provisional, .ephemeral: s = "granted"
      case .denied: s = "denied"
      default: s = "unknown"
      }
      DispatchQueue.main.async { done(s) }
    }
  }

  private static func data(_ info: [AnyHashable: Any]) -> [String: Any]? {
    guard let kind = info["kind"] as? String, kind == "cheer" else { return nil }
    var d: [String: Any] = ["kind": kind]
    if let gid = info["gid"] as? String { d["gid"] = gid }
    return d
  }

  func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    guard on else { return }
    let t = deviceToken.map { String(format: "%02x", $0) }.joined()
    token = t
    channel?.invokeMethod("token", arguments: t)
  }

  func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    guard on else { return }
    NSLog("apns: \(error.localizedDescription)")
  }

  // A Cheer while the app is open: nothing pops up (as in Bluemoon); Friends reads the group again
  func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                              withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
    guard on, let d = ApnsBridge.data(notification.request.content.userInfo) else { return }
    channel?.invokeMethod("message", arguments: d)
    completionHandler([])
  }

  // A Cheer tapped: Friends, on that group
  func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                              withCompletionHandler completionHandler: @escaping () -> Void) {
    guard on, let d = ApnsBridge.data(response.notification.request.content.userInfo) else { return }
    pending = d
    channel?.invokeMethod("open", arguments: d)
    completionHandler()
  }
}

/// The iPhone side of lib/native/haptics.dart and lib/native/device.dart (the Android side is Haptics.kt and MainActivity.kt).
/// Vibration uses the system haptics (UIFeedbackGenerator), which keep working when the ring/silent switch is on silent,
/// like the keyboard (docs/haptics.md). Only the app's own Vibration switch (checked in Dart) and the phone's
/// Settings > Sounds & Haptics > System Haptics turn them off.
final class LightlyNative: NSObject, FlutterPlugin {
  private lazy var selection = UISelectionFeedbackGenerator()
  private lazy var light = UIImpactFeedbackGenerator(style: .light)
  private lazy var soft = UIImpactFeedbackGenerator(style: .soft)
  private lazy var medium = UIImpactFeedbackGenerator(style: .medium)
  private lazy var notice = UINotificationFeedbackGenerator()

  static func register(with registrar: FlutterPluginRegistrar) {
    let me = LightlyNative()
    registrar.addMethodCallDelegate(me, channel: FlutterMethodChannel(name: "app.fasting/haptics", binaryMessenger: registrar.messenger()))
    registrar.addMethodCallDelegate(me, channel: FlutterMethodChannel(name: "app.fasting/device", binaryMessenger: registrar.messenger()))
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "play":
      let kind = (call.arguments as? [String: Any])?["kind"] as? String ?? ""
      DispatchQueue.main.async { self.play(kind) }
      result(nil)
    case "info":
      result(["hasVibrator": UIDevice.current.userInterfaceIdiom == .phone, "ios": UIDevice.current.systemVersion, "glass": GlassView.supported])
    case "zone":
      result(TimeZone.current.identifier)
    case "memory":
      // how much room the phone has (0.241.1): an iPhone with under 2.5 GB opens the close-up's maps at half the points
      result(["lowRam": false, "small": ProcessInfo.processInfo.physicalMemory < 2_500_000_000])
    case "awake":
      // 轻伴's moon clock (0.288.0, lib/native/device.dart): the screen stays on while the close-up is a screensaver
      let on = (call.arguments as? [String: Any])?["on"] as? Bool ?? false
      DispatchQueue.main.async { UIApplication.shared.isIdleTimerDisabled = on }
      result(nil)
    case "lowPower":
      // 轻伴's light by day rests while the phone saves its battery (0.298.0, lib/ui/qb_day.dart); the stars do not (0.328.1)
      result(ProcessInfo.processInfo.isLowPowerModeEnabled)
    case "charging":
      UIDevice.current.isBatteryMonitoringEnabled = true
      let st = UIDevice.current.batteryState
      result(st == .charging || st == .full)
    case "model":
      // the hardware name ("iPhone17,1") and the system, for a feedback message (lib/native/device.dart)
      var u = utsname()
      uname(&u)
      let hw = withUnsafePointer(to: &u.machine) { $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) } }
      result("\(hw) · iOS \(UIDevice.current.systemVersion)")
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// The same fixed vocabulary as Android: select = a wheel detent, light = a touch, hour = the hour turns,
  /// medium = a fast starts or a hold completes, success = the goal, nope = a gentle "not now", warn = check a change.
  private func play(_ kind: String) {
    switch kind {
    case "select": selection.selectionChanged()
    case "light": light.impactOccurred()
    case "hour": soft.impactOccurred()
    case "medium": medium.impactOccurred()
    case "success": notice.notificationOccurred(.success)
    case "warn": notice.notificationOccurred(.warning)
    case "nope":
      light.impactOccurred()
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { self.light.impactOccurred() }
    default: light.impactOccurred()
    }
  }
}

/// The iPhone side of lib/native/tilt.dart (0.290.0, 轻伴's Today while a fast runs): how the phone leans, as gravity
/// in the screen (x and y, -1..1), about thirty times a second, for a few points of depth round the moon. Core
/// Motion's device motion asks no permission. Silent in Low Power Mode (an empty event says "rest"). Nothing is stored
/// and nothing leaves the phone. Its own motion manager: the compass below is Bluemoon's Qibla and this is 轻伴's
/// Today, so the two never run in one app.
final class TiltBridge: NSObject, FlutterStreamHandler {
  private static let shared = TiltBridge()
  private let motion = CMMotionManager()
  private var sink: FlutterEventSink?

  static func register(with registrar: FlutterPluginRegistrar) {
    FlutterEventChannel(name: "app.fasting/tilt", binaryMessenger: registrar.messenger()).setStreamHandler(shared)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    NotificationCenter.default.addObserver(self, selector: #selector(power), name: .NSProcessInfoPowerStateDidChange, object: nil)
    start()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    NotificationCenter.default.removeObserver(self, name: .NSProcessInfoPowerStateDidChange, object: nil)
    stop()
    sink = nil
    return nil
  }

  @objc private func power() {
    DispatchQueue.main.async {
      if ProcessInfo.processInfo.isLowPowerModeEnabled {
        self.stop()
        self.sink?([Double]())
      } else {
        self.start()
      }
    }
  }

  private func start() {
    guard sink != nil, motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive, !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
    motion.deviceMotionUpdateInterval = 1.0 / 30
    motion.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
      guard let m = m else { return }
      self?.sink?([m.gravity.x, m.gravity.y])
    }
  }

  private func stop() {
    if motion.isDeviceMotionActive { motion.stopDeviceMotionUpdates() }
  }
}

/// The iPhone side of lib/native/compass.dart (0.189.0, Qibla in Ramadan mode). "mag" sends the compass heading
/// (magnetic degrees; the app turns it to true north with the World Magnetic Model, so no location permission is
/// needed); "gyro" sends the gyroscope's turn from wherever the phone pointed when it started, for when the compass is
/// disturbed and the person lines the phone up with the sun or moon instead. Nothing is stored and nothing leaves the phone.
final class CompassBridge: NSObject, FlutterStreamHandler, CLLocationManagerDelegate {
  private static let shared = CompassBridge()
  private var sink: FlutterEventSink?
  private var lm: CLLocationManager?
  private let motion = CMMotionManager()
  private var mode = "mag"
  private var flat = true
  private var lastSent = 0.0

  static func register(with registrar: FlutterPluginRegistrar) {
    FlutterMethodChannel(name: "app.fasting/compass", binaryMessenger: registrar.messenger()).setMethodCallHandler { call, result in
      if call.method == "has" {
        result(["mag": CLLocationManager.headingAvailable(), "gyro": shared.motion.isDeviceMotionAvailable])
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    FlutterEventChannel(name: "app.fasting/compass/events", binaryMessenger: registrar.messenger()).setStreamHandler(shared)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stop()
    sink = events
    mode = (arguments as? [String: Any])?["mode"] as? String ?? "mag"
    flat = true
    let gyro = mode == "gyro"
    if motion.isDeviceMotionAvailable {
      motion.deviceMotionUpdateInterval = 1.0 / 30
      // gyroscope and accelerometer only (no magnetometer), so a disturbed compass cannot pull it
      motion.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] m, _ in
        guard let self = self, let m = m else { return }
        // flat enough to read: within about 55 degrees of lying face up
        self.flat = m.gravity.z < -0.57
        if gyro {
          // yaw grows anticlockwise seen from above; a compass grows clockwise
          self.send(-m.attitude.yaw * 180 / .pi, 3)
        }
      }
    }
    if !gyro {
      let l = CLLocationManager()
      l.delegate = self
      l.headingFilter = 1
      l.headingOrientation = .portrait
      l.startUpdatingHeading()
      lm = l
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stop()
    sink = nil
    return nil
  }

  private func stop() {
    lm?.stopUpdatingHeading()
    lm?.delegate = nil
    lm = nil
    if motion.isDeviceMotionActive { motion.stopDeviceMotionUpdates() }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateHeading h: CLHeading) {
    // Android's accuracy words: 3 high (within 10 degrees), 2 medium, 1 low, 0 unreliable
    let a = h.headingAccuracy
    send(h.magneticHeading, a < 0 ? 0 : a <= 10 ? 3 : a <= 20 ? 2 : a <= 35 ? 1 : 0)
  }

  // let iOS show its own figure-8 screen when the compass needs it
  func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool { true }

  private func send(_ deg: Double, _ acc: Int) {
    let now = CACurrentMediaTime()
    if now - lastSent < 0.03 { return }
    lastSent = now
    let h = (deg.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
    sink?(["h": h, "acc": acc, "flat": flat])
  }
}

/// The iPhone side of lib/native/sounds.dart: the app's short sounds (docs/sounds.md).
/// Since 0.175.2 they are system sounds (Audio Services), like the keyboard's clicks: they play at the phone's
/// Ringer and Alerts volume, the same volume as its notifications and ringtone, not at the media volume (Tengbo,
/// 2026-12-08: "balanced based on the phone ringtone setup, especially the volume"). The ring/silent switch mutes them,
/// music keeps playing, and the haptics stay as they are (docs/haptics.md). The notification versions are copied to
/// Library/Sounds, where the system looks for a notification's sound by name (bm_goal2.wav and so on).
final class SoundPlayer: NSObject {
  static let shared = SoundPlayer()
  private var ids: [String: SystemSoundID] = [:]
  private var registrar: FlutterPluginRegistrar?

  static func register(with registrar: FlutterPluginRegistrar) {
    shared.registrar = registrar
    let channel = FlutterMethodChannel(name: "app.fasting/sounds", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in shared.handle(call, result: result) }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let a = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "load":
      for (name, asset) in (a["files"] as? [String: String]) ?? [:] where ids[name] == nil {
        guard let path = path(asset) else { continue }
        var id: SystemSoundID = 0
        if AudioServicesCreateSystemSoundID(URL(fileURLWithPath: path) as CFURL, &id) == kAudioServicesNoError {
          ids[name] = id
        }
      }
      install((a["notify"] as? [String: String]) ?? [:])
      result(nil)
    case "play":
      if let name = a["name"] as? String, let id = ids[name] {
        AudioServicesPlaySystemSound(id)
      }
      result(nil)
    case "stop":
      // system sounds are short and cannot be stopped; nothing in the app stops one any more (the hold sound went in 0.167.0)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func path(_ asset: String) -> String? {
    guard let key = registrar?.lookupKey(forAsset: asset) else { return nil }
    return Bundle.main.path(forResource: key, ofType: nil)
  }

  /// Library/Sounds/<file>, copied from the app's assets when missing or changed.
  private func install(_ files: [String: String]) {
    let fm = FileManager.default
    guard let lib = fm.urls(for: .libraryDirectory, in: .userDomainMask).first else { return }
    let dir = lib.appendingPathComponent("Sounds", isDirectory: true)
    try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
    for (file, asset) in files {
      guard let src = path(asset) else { continue }
      let dst = dir.appendingPathComponent(file)
      // compared by content: a sound made softer or louder keeps its length (0.175.2), so a size check would miss it
      if let a = fm.contents(atPath: dst.path), let b = fm.contents(atPath: src), a == b { continue }
      try? fm.removeItem(at: dst)
      try? fm.copyItem(atPath: src, toPath: dst.path)
    }
  }
}

/// Apple's Liquid Glass (UIGlassEffect, iOS 26) as a Flutter platform view: the tab bar's glass itself, a capsule that bends
/// and tints with whatever the app draws behind it. Flutter draws the tabs, the pill and the labels on top and takes the taps,
/// so this view only shows the material. Built with an older SDK, or on an older iPhone, it reports itself unsupported and
/// the app keeps its own glass.
final class GlassFactory: NSObject, FlutterPlatformViewFactory {
  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    GlassView(frame: frame)
  }
}

final class GlassView: NSObject, FlutterPlatformView {
  private let glass: UIVisualEffectView

  static var supported: Bool {
    #if compiler(>=6.2)
    if #available(iOS 26.0, *) { return true }
    #endif
    return false
  }

  init(frame: CGRect) {
    #if compiler(>=6.2)
    if #available(iOS 26.0, *) {
      let effect = UIGlassEffect()
      glass = UIVisualEffectView(effect: effect)
      glass.cornerConfiguration = .capsule()
    } else {
      glass = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
    }
    #else
    glass = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
    #endif
    glass.frame = frame
    glass.isUserInteractionEnabled = false
    super.init()
  }

  func view() -> UIView { glass }
}

/// Apple's own tab bar (UITabBar) as a Flutter platform view, used on iOS 26 and later (lib/ui/native_tab_bar.dart). On those
/// iPhones UIKit draws it in Liquid Glass and gives it Apple's interactive selection: press and drag along the bar and the
/// selected tab lifts into a glass lens that magnifies the icon and flows from tab to tab, exactly as in Apple's own apps.
/// Flutter sends the tabs (title + SF Symbol), the selected one, the tint and light or dark; the bar sends back the tab tapped.
final class TabBarFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    NativeTabBar(frame: frame, id: viewId, args: args as? [String: Any] ?? [:], messenger: messenger)
  }
}

/// The bar's frame on the Flutter side: after each layout it says how tall the bar wants to be, so Flutter sizes the view to it
/// (no empty strip above the bar that would catch touches meant for the page).
final class TabBarBox: UIView {
  var onHeight: ((CGFloat) -> Void)?
  private var told: CGFloat = 0
  weak var bar: UITabBar?

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let bar = bar, bounds.width > 0 else { return }
    let h = ceil(bar.sizeThatFits(CGSize(width: bounds.width, height: .greatestFiniteMagnitude)).height)
    if h > 0 && abs(h - told) > 0.5 {
      told = h
      onHeight?(h)
    }
  }

  override func safeAreaInsetsDidChange() {
    super.safeAreaInsetsDidChange()
    setNeedsLayout()
  }
}

final class NativeTabBar: NSObject, FlutterPlatformView, UITabBarDelegate {
  private let box: TabBarBox
  private let bar = UITabBar()
  private let channel: FlutterMethodChannel
  private var ids: [Int] = []
  private var titles: [String] = []
  private var symbols: [String] = []

  init(frame: CGRect, id: Int64, args: [String: Any], messenger: FlutterBinaryMessenger) {
    box = TabBarBox(frame: frame)
    box.backgroundColor = .clear
    channel = FlutterMethodChannel(name: "lightly/tabbar_\(id)", binaryMessenger: messenger)
    super.init()
    box.bar = bar
    box.onHeight = { [weak self] h in self?.channel.invokeMethod("height", arguments: Double(h)) }
    bar.delegate = self
    bar.translatesAutoresizingMaskIntoConstraints = false
    box.addSubview(bar)
    NSLayoutConstraint.activate([
      bar.leadingAnchor.constraint(equalTo: box.leadingAnchor),
      bar.trailingAnchor.constraint(equalTo: box.trailingAnchor),
      bar.topAnchor.constraint(equalTo: box.topAnchor),
      bar.bottomAnchor.constraint(equalTo: box.bottomAnchor),
    ])
    apply(args)
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "update", let a = call.arguments as? [String: Any] { self?.apply(a) }
      result(nil)
    }
  }

  func view() -> UIView { box }

  /// tabs: [{id, title, symbol, selectedSymbol}], selected: the id shown as chosen, tint: ARGB, dark: Bool
  private func apply(_ a: [String: Any]) {
    if let dark = a["dark"] as? Bool { box.overrideUserInterfaceStyle = dark ? .dark : .light }
    if let t = a["tint"] as? NSNumber {
      let v = t.uint32Value
      bar.tintColor = UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                              blue: CGFloat(v & 0xFF) / 255, alpha: CGFloat((v >> 24) & 0xFF) / 255)
    }
    if let tabs = a["tabs"] as? [[String: Any]] {
      let newIds = tabs.map { ($0["id"] as? Int) ?? 0 }
      let newTitles = tabs.map { ($0["title"] as? String) ?? "" }
      let newSymbols = tabs.map { ($0["symbol"] as? String) ?? "circle" }
      let same = newIds == ids && newTitles == titles && newSymbols == symbols && (bar.items?.count ?? 0) == tabs.count
      if !same {
        ids = newIds
        titles = newTitles
        symbols = newSymbols
        let items = tabs.enumerated().map { pair -> UITabBarItem in
          let i = pair.offset, t = pair.element
          let item = UITabBarItem(title: newTitles[i], image: NativeTabBar.image(newSymbols[i]),
                                  selectedImage: NativeTabBar.image((t["selectedSymbol"] as? String) ?? newSymbols[i]))
          item.tag = newIds[i]
          item.accessibilityIdentifier = newSymbols[i]
          item.accessibilityLabel = newTitles[i]
          return item
        }
        bar.setItems(items, animated: false)
      }
    }
    if let sel = a["selected"] as? Int, let item = bar.items?.first(where: { $0.tag == sel }), bar.selectedItem !== item {
      bar.selectedItem = item
    }
  }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    channel.invokeMethod("select", arguments: item.tag)
  }

  /// An SF Symbol by name, or `img:Name` for a template picture in the asset catalog (轻伴's 节后轻断季 icons, 0.213.0,
  /// drawn by mobile/tool/spring_tab_icons.mjs); the bar tints it like a symbol.
  static func image(_ name: String) -> UIImage? {
    if name.hasPrefix("img:") {
      return UIImage(named: String(name.dropFirst(4)))?.withRenderingMode(.alwaysTemplate)
    }
    return UIImage(systemName: name)
  }
}
