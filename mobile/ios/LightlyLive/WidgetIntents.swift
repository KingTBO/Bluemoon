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

@available(iOS 17.0, *)
struct StartFastIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "开始断食"
  static var isDiscoverable = false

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
    if let h = handler { await h(op, at) }
    WidgetCenter.shared.reloadTimelines(ofKind: "HomeWidget")
  }
}
