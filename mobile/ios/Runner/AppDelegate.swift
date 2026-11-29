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
      // Apple's own Liquid Glass material (kept for any glass surface the app may still want)
      r.register(GlassFactory(), withId: "lightly/glass")
      // Apple's own tab bar on iOS 26 and later: the real Liquid Glass bar, with the lens that lifts and slides under a finger
      r.register(TabBarFactory(messenger: r.messenger()), withId: "lightly/tabbar")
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
/// (no empty strip above the bar that would catch touches meant for the page). While the bar is small it stays quiet, so the
/// view keeps its full height and nothing on the Flutter side jumps.
final class TabBarBox: UIView {
  var onHeight: ((CGFloat) -> Void)?
  var quiet = false
  private var told: CGFloat = 0
  weak var bar: UITabBar?

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let bar = bar, bounds.width > 0, !quiet else { return }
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
  private var mini = false
  private var fullWidth: NSLayoutConstraint!
  private var smallWidth: NSLayoutConstraint!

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
    // full: the bar spans the view; small: it narrows around its centre to a pill of icons (the width is set per tab count)
    fullWidth = bar.widthAnchor.constraint(equalTo: box.widthAnchor)
    smallWidth = bar.widthAnchor.constraint(equalToConstant: 264)
    NSLayoutConstraint.activate([
      bar.centerXAnchor.constraint(equalTo: box.centerXAnchor),
      bar.widthAnchor.constraint(lessThanOrEqualTo: box.widthAnchor),
      fullWidth,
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

  /// tabs: [{id, title, symbol, selectedSymbol}], selected: the id shown as chosen, tint: ARGB, dark: Bool, mini: Bool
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
          let item = UITabBarItem(title: mini ? nil : newTitles[i], image: UIImage(systemName: newSymbols[i]),
                                  selectedImage: UIImage(systemName: (t["selectedSymbol"] as? String) ?? newSymbols[i]))
          item.tag = newIds[i]
          item.accessibilityIdentifier = newSymbols[i]
          item.accessibilityLabel = newTitles[i]
          return item
        }
        bar.setItems(items, animated: false)
        smallWidth.constant = 40 + 56 * CGFloat(tabs.count)
      }
    }
    if let sel = a["selected"] as? Int, let item = bar.items?.first(where: { $0.tag == sel }), bar.selectedItem !== item {
      bar.selectedItem = item
    }
    if let m = a["mini"] as? Bool, m != mini { setMini(m) }
  }

  /// Scrolled down, the bar shrinks to a narrow pill of icons around its centre, as the app's own bar does on other phones;
  /// scrolled back up it opens out again with its titles. Apple's spring; Reduce Motion: no glide.
  private func setMini(_ m: Bool) {
    mini = m
    box.quiet = m
    if m {
      fullWidth.isActive = false
      smallWidth.isActive = true
    } else {
      smallWidth.isActive = false
      fullWidth.isActive = true
    }
    for (i, item) in (bar.items ?? []).enumerated() { item.title = m ? nil : (i < titles.count ? titles[i] : nil) }
    if UIAccessibility.isReduceMotionEnabled || box.window == nil {
      box.layoutIfNeeded()
    } else {
      UIView.animate(withDuration: 0.5, delay: 0, usingSpringWithDamping: 0.86, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
        self.box.layoutIfNeeded()
      }
    }
  }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    channel.invokeMethod("select", arguments: item.tag)
  }
}
