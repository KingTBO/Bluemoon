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

  static let red = UIColor(red: 0xB7 / 255, green: 0x31 / 255, blue: 0x2C / 255, alpha: 1) // 轻伴's seal red

  static func page(now: Date = Date()) -> ShieldConfiguration {
    ShieldConfiguration(
      backgroundBlurStyle: .systemThickMaterial,
      backgroundColor: nil,
      icon: UIImage(systemName: "moon.stars.fill")?.withTintColor(red, renderingMode: .alwaysOriginal),
      title: ShieldConfiguration.Label(text: "正在断食", color: .label),
      subtitle: ShieldConfiguration.Label(text: words(snapshot(), now: now), color: .secondaryLabel),
      primaryButtonLabel: ShieldConfiguration.Label(text: "好", color: .white),
      primaryButtonBackgroundColor: red,
      secondaryButtonLabel: nil
    )
  }

  /// "还剩 4 小时 12 分，结束于 02:00。想打开，就先在轻伴里结束这次断食。"
  static func words(_ snap: [String: Any]?, now: Date) -> String {
    let out = "想打开，就先在轻伴里结束这次断食。"
    guard let g = (snap?["goal"] as? NSNumber)?.doubleValue else { return out }
    let goal = Date(timeIntervalSince1970: g / 1000)
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.dateFormat = "HH:mm"
    let left = Int(goal.timeIntervalSince(now) / 60)
    if left <= 0 { return "已经达到目标了（\(f.string(from: goal))）。\(out)" }
    let h = left / 60, m = left % 60
    let time = h > 0 ? (m > 0 ? "\(h) 小时 \(m) 分" : "\(h) 小时") : "\(m) 分钟"
    return "还剩 \(time)，结束于 \(f.string(from: goal))。\(out)"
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
