import AVFoundation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    LiveFast.registerBackground() // the running fast's Live Activity, refreshed in the background
    // the phone-made notifications (lib/native/notify.dart, flutter_local_notifications) and Cheers (firebase_messaging)
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let r = engineBridge.pluginRegistry.registrar(forPlugin: "LightlyNative") {
      LightlyNative.register(with: r)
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

/// The iPhone side of lib/native/sounds.dart: the app's short sounds (the set "Light", docs/sounds.md).
/// The audio session is Ambient: the sounds mix with whatever music is playing (never stop it), and the ring/silent
/// switch silences them, like the keyboard's clicks (the haptics keep working on silent). The notification versions are
/// copied to Library/Sounds, where the system looks for a notification's sound by name (bm_goal.wav and so on).
final class SoundPlayer: NSObject {
  static let shared = SoundPlayer()
  private var players: [String: AVAudioPlayer] = [:]
  private var fades: [String: Int] = [:]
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
      try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
      for (name, asset) in (a["files"] as? [String: String]) ?? [:] where players[name] == nil {
        guard let path = path(asset), let p = try? AVAudioPlayer(contentsOf: URL(fileURLWithPath: path)) else { continue }
        p.prepareToPlay()
        players[name] = p
      }
      install((a["notify"] as? [String: String]) ?? [:])
      result(nil)
    case "play":
      if let name = a["name"] as? String, let p = players[name] {
        fades[name, default: 0] += 1 // a fade still running for this sound must not stop the new one
        p.stop()
        p.currentTime = 0
        p.volume = 1
        p.play()
      }
      result(nil)
    case "stop":
      if let name = a["name"] as? String, let p = players[name], p.isPlaying {
        let fade = Double((a["fadeMs"] as? Int) ?? 0) / 1000
        fades[name, default: 0] += 1
        let token = fades[name]
        p.setVolume(0, fadeDuration: fade)
        DispatchQueue.main.asyncAfter(deadline: .now() + fade) { [weak self] in
          guard self?.fades[name] == token else { return }
          p.stop()
          p.currentTime = 0
          p.volume = 1
        }
      }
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
      func size(_ p: String) -> Int { ((try? fm.attributesOfItem(atPath: p))?[.size] as? NSNumber)?.intValue ?? -1 }
      if size(dst.path) == size(src) { continue }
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
          let item = UITabBarItem(title: newTitles[i], image: UIImage(systemName: newSymbols[i]),
                                  selectedImage: UIImage(systemName: (t["selectedSymbol"] as? String) ?? newSymbols[i]))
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
}
