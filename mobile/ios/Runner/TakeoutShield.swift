import FamilyControls
import Flutter
import ManagedSettings
import SwiftUI
import UIKit

/// 轻伴's 断食时挡外卖 (lib/native/takeout_shield.dart; Tengbo, 2026-12-20: "免费 全断食期 限制外卖app 如果想打开 则需要
/// 取消断食", then "把会员的那部分先去掉 后面再加"): the takeout apps she picked are shielded for the whole fast and let go
/// when it ends. The shield has no "open" button: the one way out is ending the fast in 轻伴. Apple's Screen Time
/// interface (Family Controls, individual authorization, iOS 16+) does the shielding: the app only ever holds opaque
/// tokens for what she picked, never the apps' names, and learns nothing about how long anything was used.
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

  /// Shields the picked apps while a fast runs (a snapshot with "start", not Care mode, not a Ramadan fast), else lets
  /// them go. Called with each new snapshot, and after the switch or the pick changes.
  static func follow(_ snap: [String: Any]?) {
    guard edition else { return }
    let fasting = snap?["start"] != nil && snap?["care"] == nil && snap?["ram"] == nil
    guard on, fasting, AuthorizationCenter.shared.authorizationStatus == .approved, count > 0 else {
      store.clearAllSettings()
      share(goal: nil)
      return
    }
    share(goal: snap?["goal"])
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
    guard let id = Bundle.main.bundleIdentifier, let d = UserDefaults(suiteName: "group." + id) else { return }
    if let g = (goal as? NSNumber)?.doubleValue { d.set(g, forKey: "goal") } else { d.removeObject(forKey: "goal") }
  }
}

/// The channel "app.fasting/shield": status, auth (Apple's own sheet with Face ID or the passcode), pick (Apple's own
/// app list) and setOn.
final class TakeoutShieldBridge: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "app.fasting/shield", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(TakeoutShieldBridge(), channel: ch)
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
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 16.0, *)
  private func status() -> [String: Any] {
    ["ok": true, "auth": TakeoutShield.auth, "on": TakeoutShield.on, "count": TakeoutShield.count]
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
