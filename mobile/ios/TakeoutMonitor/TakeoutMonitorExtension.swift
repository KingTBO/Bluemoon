import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

/// Puts 轻伴's takeout shield back when a pass is over, even with 轻伴 closed (../Runner/TakeoutShield.swift, "The
/// pass"; Tengbo, 2026-12-21: 15 minutes a week, the fast keeps running and the shield comes back by itself). The app
/// sets a schedule that begins at the minute the pass ends, and Apple wakes this extension as it begins. It does one
/// thing: if a fast is still shielded and the pass's time has come, it shields her pick again. It keeps no count and
/// reads nothing about what she used; the minutes are Dart's (lib/core/takeout_pass.dart).
///
/// Since 0.282.0 it also lets the shield go at the fast's goal (Tengbo, 2026-12-21: "只要是用户到了goal reached的时间了
/// 那么app的限制就应该要解除掉"): the app sets a second pair of schedules, "qingban.takeout.goal", that begin at the goal's
/// minute, and from then on nothing here shields again until the app starts a new fast.
///
/// Everything it needs is in the App Group the app writes ("group." + the app's id): "fasting", "goal" and "passUntil" (ms) and
/// "pick", a copy of Apple's opaque selection. The named store "takeout" is the app's own, which Apple shares with the
/// app's extensions.
final class TakeoutMonitorExtension: DeviceActivityMonitor {
  override func intervalDidStart(for activity: DeviceActivityName) {
    super.intervalDidStart(for: activity)
    Self.act(activity)
  }

  /// The schedule's end, 16 minutes later: the same again, should the start have come too early or not at all.
  override func intervalDidEnd(for activity: DeviceActivityName) {
    super.intervalDidEnd(for: activity)
    Self.act(activity)
  }

  static func act(_ activity: DeviceActivityName) {
    if activity.rawValue.hasPrefix("qingban.takeout.goal") { lift() } else { back() }
  }

  static var group: UserDefaults? {
    UserDefaults(suiteName: "group." + (Bundle.main.bundleIdentifier ?? "").replacingOccurrences(of: ".TakeoutMonitor", with: ""))
  }

  /// The goal's minute: the apps are let go. The fast itself is 轻伴's and runs on.
  static func lift() {
    guard let g = group else { return }
    let goal = g.double(forKey: "goal"), now = Date().timeIntervalSince1970 * 1000
    // no fast any more, a goal that moved later, or Apple called before the minute
    guard goal > 0, now >= goal - 2000 else { return }
    ManagedSettingsStore(named: ManagedSettingsStore.Name("takeout")).clearAllSettings()
    g.set(false, forKey: "fasting")
  }

  static func back() {
    guard let g = group else { return }
    let until = g.double(forKey: "passUntil"), now = Date().timeIntervalSince1970 * 1000
    // the goal came while the apps were open: they stay open
    let goal = g.double(forKey: "goal")
    if goal > 0, now >= goal { return lift() }
    // no pass (she put the shield back herself, and the app did it), or Apple called before the pass's minute
    guard until > 0, now >= until - 2000 else { return }
    // the fast ended meanwhile: nothing to shield
    guard g.bool(forKey: "fasting"), let d = g.data(forKey: "pick"),
          let s = try? PropertyListDecoder().decode(FamilyActivitySelection.self, from: d) else { return }
    let store = ManagedSettingsStore(named: ManagedSettingsStore.Name("takeout"))
    store.shield.applications = s.applicationTokens.isEmpty ? nil : s.applicationTokens
    store.shield.applicationCategories = s.categoryTokens.isEmpty ? nil : .specific(s.categoryTokens)
    store.shield.webDomains = s.webDomainTokens.isEmpty ? nil : s.webDomainTokens
    store.shield.webDomainCategories = s.categoryTokens.isEmpty ? nil : .specific(s.categoryTokens)
  }
}
