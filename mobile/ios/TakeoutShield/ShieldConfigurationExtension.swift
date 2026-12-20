import ManagedSettings
import ManagedSettingsUI
import Security
import UIKit

/// The page iOS shows over a takeout app she picked, while a fast runs (轻伴's 断食时挡外卖, ../Runner/TakeoutShield.swift;
/// Tengbo, 2026-12-20, picked the free version: shielded the whole fast, and to open the app she ends the fast). Apple
/// draws the page and fixes its layout; we choose only the icon, the colours, the words and the two buttons' words. The
/// buttons (../TakeoutShieldAction): 前往轻伴 closes the app and leaves a notification that opens 轻伴, 我再等等 closes it.
/// There is no "open anyway" and no timer, and the words never scold. Past the goal it says so kindly.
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

  /// "还剩 4 小时 12 分 · 18:42 结束\n结束断食后，就能打开"
  static func words(_ snap: [String: Any]?, now: Date) -> String {
    let out = "结束断食后，就能打开"
    guard let g = shared() ?? (snap?["goal"] as? NSNumber)?.doubleValue else { return out }
    let goal = Date(timeIntervalSince1970: g / 1000)
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.dateFormat = "HH:mm"
    let left = Int(goal.timeIntervalSince(now) / 60)
    if left <= 0 { return "达成于 \(f.string(from: goal))\n\(out)" }
    let h = left / 60, m = left % 60
    let time = h > 0 ? (m > 0 ? "\(h) 小时 \(m) 分" : "\(h) 小时") : "\(m) 分钟"
    return "还剩 \(time) · \(f.string(from: goal)) 结束\n\(out)"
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
