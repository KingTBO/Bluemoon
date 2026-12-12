import AppIntents
import Foundation
import WidgetKit

// Start and End on 轻伴's medium widget (Tengbo, 2026-12-12: "我们widget上没有按键 可以直接通过widget来用 就是用来开始或者
// 结束 断食", then picked "开始直接开始，结束要点两下"). Start starts the fast without opening the app. While a fast runs the
// widget shows 结束; the first tap only arms it (ArmEndIntent in HomeWidgets.swift, which runs in the widget extension and
// turns the button into 「再点一下结束」 for a few seconds), and the second tap ends the fast, so a touch in a pocket never ends
// one.
//
// This file is compiled into BOTH the app (Runner) and the widget extension (LightlyLive). The two intents are Live
// Activity intents, so the system runs perform() in the app's own process, where AppDelegate has set
// `WidgetCommands.handler` (HomeWidgetsBridge.command): it keeps the tap, redraws the widget at once, and hands it to Dart
// (lib/native/home_widgets.dart, HomeWidgets.apply), which starts or ends the fast as Today would, so the Live Activity,
// the notifications and Friends follow. If Dart is not running yet, the tap waits on the phone and Dart applies it, with
// the time of the tap, when the app next opens.
//
// 0.236.1 (Tengbo on a real iPhone, 2026-12-12: "我按开始断食 啥也没有发生 ... 灵动岛没有出来"): since iOS 27 an intent built
// into more than one target may run in any of them unless it says where (`allowedExecutionTargets`), and his tap ran in the
// widget extension, where there is no app to hand it to, so nothing happened. Both intents now ask for the app (`.main`).
// Should one still run in the extension (an older iPhone deciding otherwise), the extension keeps the tap inside the
// snapshot and changes the snapshot itself, so the widget shows it at once and the app takes the tap when it opens.

@available(iOS 17.0, *)
struct StartFastIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "开始断食"
  static var isDiscoverable = false
  /// in the app, never the widget extension (iOS 27 runs a shared intent anywhere unless told)
  @available(iOS 27.0, *)
  static var allowedExecutionTargets: IntentExecutionTargets { .main }

  init() {}

  func perform() async throws -> some IntentResult {
    await WidgetCommands.run("start")
    return .result()
  }
}

@available(iOS 17.0, *)
struct EndFastIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "结束断食"
  static var isDiscoverable = false
  @available(iOS 27.0, *)
  static var allowedExecutionTargets: IntentExecutionTargets { .main }

  init() {}

  func perform() async throws -> some IntentResult {
    await WidgetCommands.run("end")
    return .result()
  }
}

/// Where a widget's Start or End goes. Set by the app (AppDelegate); nil in the widget extension, where these intents
/// are only named so the widget's buttons can refer to them.
enum WidgetCommands {
  static var handler: ((String, Date) async -> Void)?

  static func run(_ op: String) async {
    let at = Date()
    if let h = handler {
      await h(op, at)
    } else {
      // run in the widget extension after all: keep the tap for the app and show it on the widget now
      WidgetSnapshot.keep(op, at: at)
    }
    WidgetCenter.shared.reloadTimelines(ofKind: "HomeWidget")
  }
}

/// The snapshot the app hands the widgets (a keychain item in the group both share), read and changed from either side.
/// Queries name no group: a read finds the item in any group this process may use, and an update changes it where it is.
enum WidgetSnapshot {
  static let service = "app.fasting.widgets"
  static let tapsKey = "taps"

  /// the main app's id (the item is filed under it): this process's own id without ".LightlyLive"
  static var appId: String {
    (Bundle.main.bundleIdentifier ?? "").replacingOccurrences(of: ".LightlyLive", with: "")
  }

  private static var query: [String: Any] {
    [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: appId]
  }

  static func read() -> [String: Any]? {
    var q = query
    q[kSecReturnData as String] = true
    q[kSecMatchLimit as String] = kSecMatchLimitOne
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
    return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
  }

  @discardableResult static func write(_ o: [String: Any]) -> Bool {
    guard let d = try? JSONSerialization.data(withJSONObject: o) else { return false }
    return SecItemUpdate(query as CFDictionary, [kSecValueData as String: d] as CFDictionary) == errSecSuccess
  }

  /// The snapshot as a tap leaves it, until the app sends the real one: a fast from `at` to the plan's hours, or the
  /// eating window after one.
  static func patch(_ o: inout [String: Any], _ op: String, at: Date) {
    let ms = at.timeIntervalSince1970 * 1000, h = 3_600_000.0
    if op == "start" {
      guard o["start"] == nil else { return }
      let planH = (o["planH"] as? NSNumber)?.doubleValue ?? 16
      o["start"] = Int64(ms)
      o["goal"] = Int64(ms + planH * h)
      for k in ["rest", "restUntil", "lastMin"] { o.removeValue(forKey: k) }
    } else {
      guard let a = (o["start"] as? NSNumber)?.doubleValue, let g = (o["goal"] as? NSNumber)?.doubleValue, ms > a, g > a else { return }
      for k in ["start", "goal", "ram", "next"] { o.removeValue(forKey: k) }
      if ms - a >= h / 6 { // under 10 minutes a fast is not kept
        let goalH = (g - a) / h
        o["rest"] = min((ms - a) / (g - a), 1)
        o["restUntil"] = Int64(ms + (goalH >= 24 ? 12 : max(24 - goalH, 0)) * h)
        o["lastMin"] = Int64(((ms - a) / 60_000).rounded())
        o.removeValue(forKey: "first")
      }
    }
  }

  /// The app's side: change the stored snapshot for a tap.
  static func patchStored(_ op: String, at: Date) {
    guard var o = read() else { return }
    patch(&o, op, at: at)
    write(o)
  }

  /// The extension's side: change the snapshot and keep the tap in it for the app ("pending").
  static func keep(_ op: String, at: Date) {
    guard var o = read() else { return }
    patch(&o, op, at: at)
    var t = o[tapsKey] as? [[String: Any]] ?? []
    t.append(["op": op, "at": Int64(at.timeIntervalSince1970 * 1000)])
    o[tapsKey] = t
    write(o)
  }

  /// Taps the extension kept, handed over once.
  static func takeTaps() -> [[String: Any]] {
    guard var o = read(), let t = o[tapsKey] as? [[String: Any]], !t.isEmpty else { return [] }
    o.removeValue(forKey: tapsKey)
    write(o)
    return t
  }
}
