import DeviceActivity
import FamilyControls
import Flutter
import ManagedSettings
import SwiftUI
import UIKit
import UserNotifications

/// 轻伴's 断食时挡外卖 (lib/native/takeout_shield.dart; Tengbo, 2026-12-20: "免费 全断食期 限制外卖app 如果想打开 则需要
/// 取消断食", then "把会员的那部分先去掉 后面再加"): the takeout apps she picked are shielded for the whole fast and let go
/// when it ends. The shield has no "open" button: the ways out are ending the fast in 轻伴 or, since 0.280.0, some of
/// her 15 minutes a week (below, "The pass"). Apple's Screen Time interface (Family Controls, individual authorization,
/// iOS 16+) does the shielding: the app only ever holds opaque tokens for what she picked, never the apps' names, and
/// learns nothing about what she does in them.
///
/// The fast's state comes from the widgets' snapshot (HomeWidgetsBridge in AppDelegate.swift), which Dart sends on every
/// change in both editions, and which a Start or End tapped on the widget changes at once: so every way a fast starts or
/// ends reaches `follow`. Off by default, never in Care mode, and only in 轻伴 (bundle id ending in .cn); in Bluemoon
/// nothing here ever runs. The shield's own words are the extension's (ios/TakeoutShield).
@available(iOS 16.0, *)
enum TakeoutShield {
  static let onKey = "qingban:takeoutOn"
  static let pickKey = "qingban:takeoutPick"
  static let store = ManagedSettingsStore(named: ManagedSettingsStore.Name("takeout"))

  /// The App Group the app shares with the shield page and the pass's timer ("group." + the app's id; only 轻伴's build
  /// has it, tool/apply_brand.dart): the running fast's goal, whether a fast is shielded now, a copy of her pick, and
  /// the pass (when it ends, the minutes left this week and that week's Monday).
  static var group: UserDefaults? { Bundle.main.bundleIdentifier.flatMap { UserDefaults(suiteName: "group." + $0) } }

  /// The pass (lib/core/takeout_pass.dart keeps the rules and the count; Tengbo, 2026-12-21: 15 minutes a week, used in
  /// pieces, the fast keeps running): until `passUntil` (ms) the shield is down although a fast runs. Putting it back
  /// with 轻伴 closed is the work of ios/TakeoutMonitor, which Apple wakes at that minute; `follow` does the same
  /// whenever the app hears of the fast again, in case Apple's timer is late.
  static var passUntil: Double { group?.double(forKey: "passUntil") ?? 0 }
  static let passActivities = [DeviceActivityName("qingban.takeout.pass"), DeviceActivityName("qingban.takeout.pass2")]
  /// The goal (0.282.0; Tengbo, 2026-12-21: "只要是用户到了goal reached的时间了 那么app的限制就应该要解除掉 而不是彻底等用户
  /// 自己结束"): the shield is for the fast she planned, so it lets go at the goal's minute, although the fast and its
  /// timer run on until she ends it. With 轻伴 closed that is ios/TakeoutMonitor again, woken by these two timers.
  static let goalActivities = [DeviceActivityName("qingban.takeout.goal"), DeviceActivityName("qingban.takeout.goal2")]
  static let goalTimerKey = "qingban:takeoutGoalTimer"
  /// The shield's own notification (ios/TakeoutShieldAction, 前往轻伴) and the one two minutes before a pass ends.
  static let noteBack = "qingban.takeout.back"
  static let noteWarn = "qingban.takeout.warn"
  static let wantKey = "qingban:takeoutWant"

  static var edition: Bool { Bundle.main.bundleIdentifier?.hasSuffix(".cn") == true }

  static var on: Bool { UserDefaults.standard.bool(forKey: onKey) }

  static var selection: FamilyActivitySelection {
    get {
      guard let d = UserDefaults.standard.data(forKey: pickKey),
            let s = try? PropertyListDecoder().decode(FamilyActivitySelection.self, from: d) else { return FamilyActivitySelection() }
      return s
    }
    set {
      if let d = try? PropertyListEncoder().encode(newValue) { UserDefaults.standard.set(d, forKey: pickKey) }
    }
  }

  static var count: Int {
    let s = selection
    return s.applicationTokens.count + s.categoryTokens.count + s.webDomainTokens.count
  }

  static var auth: String {
    switch AuthorizationCenter.shared.authorizationStatus {
    case .approved: return "approved"
    case .denied: return "denied"
    default: return "notDetermined"
    }
  }

  /// Shields the picked apps while a fast runs towards its goal (a snapshot with "start", not Care mode, not a Ramadan
  /// fast, the goal's time not reached), else lets them go. Called with each new snapshot, and after the switch or the
  /// pick changes.
  static func follow(_ snap: [String: Any]?) {
    guard edition else { return }
    let now = Date().timeIntervalSince1970 * 1000
    let goal = (snap?["goal"] as? NSNumber)?.doubleValue ?? 0
    // past the goal the fast may run on, but the shield has done its work
    let fasting = snap?["start"] != nil && snap?["care"] == nil && snap?["ram"] == nil && !(goal > 0 && goal <= now)
    guard on, fasting, AuthorizationCenter.shared.authorizationStatus == .approved, count > 0 else {
      store.clearAllSettings()
      share(goal: nil)
      group?.set(false, forKey: "fasting")
      // the fast ended, or reached its goal, while the apps were open: nothing is left to put back (Dart gives the
      // unused minutes back)
      if passUntil > 0 { stopPassTimers() }
      stopGoalTimer()
      return
    }
    share(goal: snap?["goal"])
    group?.set(true, forKey: "fasting")
    if let d = UserDefaults.standard.data(forKey: pickKey) { group?.set(d, forKey: "pick") }
    if goal > 0, goal != UserDefaults.standard.double(forKey: goalTimerKey) { startGoalTimer(goal) }
    // the pass: the apps stay open until its minute
    if passUntil > Date().timeIntervalSince1970 * 1000 {
      store.clearAllSettings()
      return
    }
    let s = selection
    store.shield.applications = s.applicationTokens.isEmpty ? nil : s.applicationTokens
    store.shield.applicationCategories = s.categoryTokens.isEmpty ? nil : .specific(s.categoryTokens)
    store.shield.webDomains = s.webDomainTokens.isEmpty ? nil : s.webDomainTokens
    store.shield.webDomainCategories = s.categoryTokens.isEmpty ? nil : .specific(s.categoryTokens)
  }

  static func followStored() { follow(WidgetSnapshot.read()) }

  /// The shield page's own extension can't read the keychain item the widgets share, so the running fast's goal goes to
  /// the App Group both share ("group." + the app's id; only 轻伴's build has it, tool/apply_brand.dart). Only the goal's
  /// time, nothing else; removed when no fast runs.
  static func share(goal: Any?) {
    guard let d = group else { return }
    if let g = (goal as? NSNumber)?.doubleValue { d.set(g, forKey: "goal") } else { d.removeObject(forKey: "goal") }
  }

  /// What Dart says about the pass: when the open one ends (ms, 0 = none), the minutes left this week and that week's
  /// Monday (the shield page's line), and the two-minute notification's time and words. A new end time lifts the
  /// shield and sets Apple's timers; none, or one that is over, puts the shield back.
  static func setPass(until: Double, left: Int, week: String, warnAt: Double, warn: String) {
    let was = passUntil, now = Date().timeIntervalSince1970 * 1000
    group?.set(left, forKey: "passLeft")
    group?.set(week, forKey: "passWeek")
    group?.set(until, forKey: "passUntil")
    if until > now {
      if until != was { startPassTimers(until: until, warnAt: warnAt, warn: warn) }
    } else {
      stopPassTimers()
    }
    followStored()
  }

  /// Apple's timer for the minute the shield returns (DeviceActivity wakes ios/TakeoutMonitor even with 轻伴 closed).
  /// A schedule must last 15 minutes or more, so it is one that begins at that minute, and the extension acts as it
  /// begins; a second one a minute later is the same again, in case the first call is missed. And one quiet
  /// notification two minutes before, so nobody is cut off while paying.
  static func startPassTimers(until: Double, warnAt: Double, warn: String) {
    let center = DeviceActivityCenter(), cal = Calendar.current
    center.stopMonitoring(passActivities)
    for (i, name) in passActivities.enumerated() {
      let start = Date(timeIntervalSince1970: until / 1000 + Double(i) * 60)
      let parts: Set<Calendar.Component> = [.hour, .minute, .second]
      let schedule = DeviceActivitySchedule(
        intervalStart: cal.dateComponents(parts, from: start),
        intervalEnd: cal.dateComponents(parts, from: start.addingTimeInterval(16 * 60)),
        repeats: false)
      do { try center.startMonitoring(name, during: schedule) } catch { NSLog("takeout pass: \(error.localizedDescription)") }
    }
    let notes = UNUserNotificationCenter.current(), now = Date().timeIntervalSince1970 * 1000
    notes.removePendingNotificationRequests(withIdentifiers: [noteWarn])
    guard warnAt > now + 1000 else { return }
    let c = UNMutableNotificationContent()
    c.title = "轻伴"
    c.body = warn
    c.threadIdentifier = noteBack
    notes.add(UNNotificationRequest(identifier: noteWarn, content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: (warnAt - now) / 1000, repeats: false)))
  }

  /// Apple's timer for the goal's minute, like the pass's: a schedule that begins then, and a second one a minute
  /// later. The goal can be more than a day away (a 36 hour fast), so the schedule names the day too.
  static func startGoalTimer(_ goal: Double) {
    let center = DeviceActivityCenter(), cal = Calendar.current
    center.stopMonitoring(goalActivities)
    for (i, name) in goalActivities.enumerated() {
      let start = Date(timeIntervalSince1970: goal / 1000 + Double(i) * 60)
      let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
      let schedule = DeviceActivitySchedule(
        intervalStart: cal.dateComponents(parts, from: start),
        intervalEnd: cal.dateComponents(parts, from: start.addingTimeInterval(16 * 60)),
        repeats: false)
      do { try center.startMonitoring(name, during: schedule) } catch { NSLog("takeout goal: \(error.localizedDescription)") }
    }
    UserDefaults.standard.set(goal, forKey: goalTimerKey)
  }

  static func stopGoalTimer() {
    guard UserDefaults.standard.double(forKey: goalTimerKey) != 0 else { return }
    DeviceActivityCenter().stopMonitoring(goalActivities)
    UserDefaults.standard.removeObject(forKey: goalTimerKey)
  }

  static func stopPassTimers() {
    DeviceActivityCenter().stopMonitoring(passActivities)
    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [noteWarn])
  }

  /// She tapped the shield's notification within the last two minutes; read once.
  static func takeWant() -> Bool {
    let at = UserDefaults.standard.double(forKey: wantKey)
    guard at > 0 else { return false }
    UserDefaults.standard.removeObject(forKey: wantKey)
    return Date().timeIntervalSince1970 - at < 120
  }
}

/// The channel "app.fasting/shield": status, auth (Apple's own sheet with Face ID or the passcode), pick (Apple's own
/// app list), setOn and pass. A tap on the shield's notification (前往轻伴) reaches Dart as "want", or with the next
/// status when Dart was not up yet, so 轻伴 can ask about her minutes.
final class TakeoutShieldBridge: NSObject, FlutterPlugin {
  static var channel: FlutterMethodChannel?

  static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "app.fasting/shield", binaryMessenger: registrar.messenger())
    let me = TakeoutShieldBridge()
    channel = ch
    registrar.addMethodCallDelegate(me, channel: ch)
    registrar.addApplicationDelegate(me)
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                              withCompletionHandler completionHandler: @escaping () -> Void) {
    guard #available(iOS 16.0, *), TakeoutShield.edition, response.notification.request.identifier == TakeoutShield.noteBack else { return }
    UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: TakeoutShield.wantKey)
    TakeoutShieldBridge.channel?.invokeMethod("want", arguments: nil)
    completionHandler()
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 16.0, *), TakeoutShield.edition else {
      result(["ok": false])
      return
    }
    switch call.method {
    case "status":
      result(status())
    case "auth":
      Task { @MainActor in
        try? await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        TakeoutShield.followStored()
        result(self.status())
      }
    case "pick":
      DispatchQueue.main.async { self.pick { result(self.status()) } }
    case "setOn":
      UserDefaults.standard.set(call.arguments as? Bool == true, forKey: TakeoutShield.onKey)
      TakeoutShield.followStored()
      result(status())
    case "pass":
      let a = call.arguments as? [String: Any]
      TakeoutShield.setPass(
        until: (a?["until"] as? NSNumber)?.doubleValue ?? 0,
        left: (a?["left"] as? NSNumber)?.intValue ?? 0,
        week: a?["week"] as? String ?? "",
        warnAt: (a?["warnAt"] as? NSNumber)?.doubleValue ?? 0,
        warn: a?["warn"] as? String ?? "")
      result(status())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 16.0, *)
  private func status() -> [String: Any] {
    // every look is also a chance to put the shield back after a pass, should Apple's timer be late
    TakeoutShield.followStored()
    return ["ok": true, "auth": TakeoutShield.auth, "on": TakeoutShield.on, "count": TakeoutShield.count, "want": TakeoutShield.takeWant()]
  }

  /// Apple's own list of apps, in a sheet; Done keeps the pick, Cancel keeps the old one.
  @available(iOS 16.0, *)
  private func pick(done: @escaping () -> Void) {
    guard let root = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController else {
      done()
      return
    }
    var top = root
    while let p = top.presentedViewController { top = p }
    var host: UIViewController?
    let view = PickView(selection: TakeoutShield.selection) { picked in
      if let picked {
        TakeoutShield.selection = picked
        TakeoutShield.followStored()
      }
      host?.dismiss(animated: true) { done() }
    }
    let h = UIHostingController(rootView: view)
    h.isModalInPresentation = true
    host = h
    top.present(h, animated: true)
  }
}

@available(iOS 16.0, *)
private struct PickView: View {
  @State var selection: FamilyActivitySelection
  let finish: (FamilyActivitySelection?) -> Void

  var body: some View {
    NavigationView {
      FamilyActivityPicker(selection: $selection)
        .navigationTitle("要挡的 App")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("取消") { finish(nil) } }
          ToolbarItem(placement: .confirmationAction) { Button("完成") { finish(selection) }.bold() }
        }
    }
    .navigationViewStyle(.stack)
  }
}
