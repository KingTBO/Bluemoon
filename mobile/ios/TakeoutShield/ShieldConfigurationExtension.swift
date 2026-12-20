import ManagedSettings
import ManagedSettingsUI
import Security
import UIKit

/// The page iOS shows over a takeout app she picked, while a fast runs (轻伴's 断食时挡外卖, ../Runner/TakeoutShield.swift;
/// Tengbo, 2026-12-20, picked the free version: shielded the whole fast, and to open the app she ends the fast). Apple
/// draws the page; we choose only the icon, the colours, two lines of words and the button's word. One button, 好, which
/// closes the app: there is no "open anyway" and no timer, and the words never scold. Past the goal it says so kindly.
///
/// The time left comes from the widgets' snapshot (the keychain item the app shares with its extensions, filed under the
/// app's own id), so the page needs nothing from the app while it shows. Without it, the words just leave the time out.
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
  override func configuration(shielding application: Application) -> ShieldConfiguration { Self.page() }
  override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration { Self.page() }
  override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { Self.page() }
  override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration { Self.page() }

  /// Tengbo's pick of the page's look (board takeout-shield/qingban-shield-page-options.png): 乙 · 夜空真月亮, the night
  /// sky of Today with its real Moon, white words and a gold button, solid, so the takeout app's colours never show
  /// through (his first try had Apple's blur: "这个页面也太丑了").
  static let night = UIColor(red: 0x0E / 255, green: 0x14 / 255, blue: 0x30 / 255, alpha: 1)
  static let gold = UIColor(red: 1, green: 0xCC / 255, blue: 0, alpha: 1)

  static func page(now: Date = Date()) -> ShieldConfiguration {
    ShieldConfiguration(
      backgroundBlurStyle: nil,
      backgroundColor: night,
      icon: UIImage(named: "ShieldMoon") ?? UIImage(systemName: "moon.fill")?.withTintColor(gold, renderingMode: .alwaysOriginal),
      title: ShieldConfiguration.Label(text: "正在断食", color: .white),
      subtitle: ShieldConfiguration.Label(text: words(snapshot(), now: now), color: UIColor.white.withAlphaComponent(0.72)),
      primaryButtonLabel: ShieldConfiguration.Label(text: "好", color: UIColor(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1E / 255, alpha: 1)),
      primaryButtonBackgroundColor: gold,
      secondaryButtonLabel: nil
    )
  }

  /// "还剩 4 小时 12 分，结束于 02:00。想打开，就先在轻伴里结束这次断食。"
  static func words(_ snap: [String: Any]?, now: Date) -> String {
    let out = "想打开，就先在轻伴里结束这次断食。"
    guard let g = (snap?["goal"] as? NSNumber)?.doubleValue ?? shared() else { return out }
    let goal = Date(timeIntervalSince1970: g / 1000)
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.dateFormat = "HH:mm"
    let left = Int(goal.timeIntervalSince(now) / 60)
    if left <= 0 { return "已经达到目标了（\(f.string(from: goal))）。\n\(out)" }
    let h = left / 60, m = left % 60
    let time = h > 0 ? (m > 0 ? "\(h) 小时 \(m) 分" : "\(h) 小时") : "\(m) 分钟"
    return "还剩 \(time)，结束于 \(f.string(from: goal))。\n\(out)"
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
