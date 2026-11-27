import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let r = engineBridge.pluginRegistry.registrar(forPlugin: "LightlyNative") {
      LightlyNative.register(with: r)
    }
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
      result(["hasVibrator": UIDevice.current.userInterfaceIdiom == .phone, "ios": UIDevice.current.systemVersion])
    case "zone":
      result(TimeZone.current.identifier)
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
