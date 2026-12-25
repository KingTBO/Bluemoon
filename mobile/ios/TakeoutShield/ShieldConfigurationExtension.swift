import ManagedSettings
import ManagedSettingsUI
import Security
import UIKit

/// The page iOS shows over a takeout app she picked, while a fast runs (轻伴's 断食时挡外卖, ../Runner/TakeoutShield.swift;
/// Tengbo, 2026-12-20, picked the free version: shielded the whole fast, and to open the app she ends the fast). Apple
/// draws the page and fixes its layout; we choose only the icon, the colours, the words and the two buttons' words. The
/// buttons (../TakeoutShieldAction): 前往轻伴 closes the app and leaves a notification that opens 轻伴, 我再等等 closes it.
/// There is no "open anyway" on the page, and the words never scold. Past the goal it says so kindly. Since 0.280.0
/// the second line says how many of her 15 minutes a week are left (lib/core/takeout_pass.dart; she uses them in 轻伴).
///
/// The time left comes from the App Group the app shares the running fast's goal through (TakeoutShield.share), or else
/// the widgets' snapshot. Without either, the words just leave the time out.
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
  override func configuration(shielding application: Application) -> ShieldConfiguration { Self.page() }
  override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration { Self.page() }
  override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { Self.page() }
  override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration { Self.page() }

  /// The page's look (board takeout-shield/qingban-shield-page-v2.png; Tengbo: "应该直接用我们的logo … 前往轻伴 … 高大上一点",
  /// and "下面的改成我再等等"): 甲 · 月白, the logo's own cream with the logo, ink title, and the logo's blue on the button.
  /// Solid, so the takeout app's colours never show through (his first try had Apple's blur: "这个页面也太丑了").
  static let paper = UIColor(red: 0xF2 / 255, green: 0xF1 / 255, blue: 0xEA / 255, alpha: 1)
  static let ink = UIColor(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1E / 255, alpha: 1)
  static let grey = UIColor(red: 0x7A / 255, green: 0x77 / 255, blue: 0x6F / 255, alpha: 1)
  static let blue = UIColor(red: 0x3B / 255, green: 0x6E / 255, blue: 0x9E / 255, alpha: 1)

  static func page(now: Date = Date()) -> ShieldConfiguration {
    ShieldConfiguration(
      backgroundBlurStyle: nil,
      backgroundColor: paper,
      icon: UIImage(named: "ShieldLogo") ?? UIImage(systemName: "moon.fill")?.withTintColor(blue, renderingMode: .alwaysOriginal),
      title: ShieldConfiguration.Label(text: "断食中", color: ink),
      subtitle: ShieldConfiguration.Label(text: words(snapshot(), now: now), color: grey),
      primaryButtonLabel: ShieldConfiguration.Label(text: "前往轻伴", color: .white),
      primaryButtonBackgroundColor: blue,
      secondaryButtonLabel: ShieldConfiguration.Label(text: "我再等等", color: grey)
    )
  }

  /// "还剩 4 小时 12 分 · 18:42 结束\n真有需要，这周还能放开 15 分钟", and with none left
  /// "…\n这周的 15 分钟用完了，周一再有\n到了目标，就会放开"
  static func words(_ snap: [String: Any]?, now: Date) -> String {
    let pass = passLeft(now)
    let out = pass > 0 ? "真有需要，这周还能放开 \(pass) 分钟" : "这周的 \(passWeekMin) 分钟用完了，周一再有\n到了目标，就会放开"
    guard let g = shared() ?? (snap?["goal"] as? NSNumber)?.doubleValue else { return out }
    let goal = Date(timeIntervalSince1970: g / 1000)
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.dateFormat = "HH:mm"
    let left = Int(goal.timeIntervalSince(now) / 60)
    // at the goal the shield lets go (0.282.0), so this is only seen for the moment before Apple's timer acts
    if left <= 0 { return "达成于 \(f.string(from: goal))\n马上放开" }
    let h = left / 60, m = left % 60
    let time = h > 0 ? (m > 0 ? "\(h) 小时 \(m) 分" : "\(h) 小时") : "\(m) 分钟"
    return "还剩 \(time) · \(f.string(from: goal)) 结束\n\(out)"
  }

  /// Her minutes for this week, as the app last wrote them to the App Group (TakeoutShield.setPass): all 15 again once
  /// the week they were counted in is over, or when the app has not written any yet. The week is its Monday as
  /// "2026-12-21", by the phone's time, like `passWeekKey` in Dart.
  static let passWeekMin = 15

  static func passLeft(_ now: Date) -> Int {
    let app = (Bundle.main.bundleIdentifier ?? "").replacingOccurrences(of: ".TakeoutShield", with: "")
    guard let g = UserDefaults(suiteName: "group." + app), g.object(forKey: "passLeft") != nil, g.string(forKey: "passWeek") == monday(now) else { return passWeekMin }
    return max(0, min(passWeekMin, g.integer(forKey: "passLeft")))
  }

  static func monday(_ now: Date) -> String {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = .current
    let back = (cal.component(.weekday, from: now) + 5) % 7 // Monday 0 ... Sunday 6
    let day = cal.date(byAdding: .day, value: -back, to: cal.startOfDay(for: now)) ?? now
    let c = cal.dateComponents([.year, .month, .day], from: day)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
  }

  /// The running fast's goal (ms) from the App Group the app shares with this extension (TakeoutShield.share): a shield
  /// extension can read its App Group, which is where the time comes from on a phone (Tengbo's first try showed no time).
  static func shared() -> Double? {
    let app = (Bundle.main.bundleIdentifier ?? "").replacingOccurrences(of: ".TakeoutShield", with: "")
    let g = UserDefaults(suiteName: "group." + app)?.double(forKey: "goal") ?? 0
    return g > 0 ? g : nil
  }

  /// The widgets' snapshot: the main app's id is this extension's without ".TakeoutShield".
  static func snapshot() -> [String: Any]? {
    let app = (Bundle.main.bundleIdentifier ?? "").replacingOccurrences(of: ".TakeoutShield", with: "")
    let q: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "app.fasting.widgets",
      kSecAttrAccount as String: app,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
    return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
  }
}
