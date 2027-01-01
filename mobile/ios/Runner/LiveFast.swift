import ActivityKit
import BackgroundTasks
import Flutter
import UIKit

/// The same attributes as LightlyLive/LightlyFastAttributes.swift: ActivityKit matches the app's and the extension's copies by
/// name and shape, so change both together.
@available(iOS 16.1, *)
struct LightlyFastAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var progress: Double
    var sun: Bool
    var reached: Bool
    var ended: Date?
    var near: Bool?
    var goalSun: Bool?
    var lit: Bool?
    var next: Int?
    var marks: [Double]?
    var hour: Bool?
  }

  var start: Date
  var goal: Date
  var goalH: Double
  var lang: String
  var ram: Bool?
  var win: Bool?
  var lastH: Double?
  var flame: Date?
}

/// The iPhone side of lib/native/live.dart: the running fast as a Live Activity (the Dynamic Island and the Lock Screen).
/// The time counts by itself on the phone. The disc's wedge and the moon or sun move when the app ticks (every minute while it
/// is open) or when iPhone's background refresh wakes the app (about every 15 minutes, when iPhone allows it).
/// iPhone ends a Live Activity 8 hours after it starts, and only an open app may start one. So each time the app opens (seen
/// here in Swift too, not only through Flutter) the Live Activity is replaced with a new one, which then lasts
/// 8 hours from that moment. Before a new one starts, any that iPhone already ended (still on the Lock Screen) is cleared,
/// as turning the Me switch off and on did by hand.
/// The goal is shown once (Tengbo's pick 3A): a quiet alert on the island when the goal comes while the app is not open.
final class LiveFast: NSObject, FlutterPlugin {
  static let refreshTask = "lightly.live.refresh"
  private static let fastKey = "lightly.live.fast"
  private static let alertedKey = "lightly.live.alerted"
  private static let beganKey = "lightly.live.began"
  /// Each opening starts the Live Activity over (0.342.1). It was only one older than an hour, for the fresh 8 hours; but a
  /// swipe can hide one from the island while its Lock Screen card stays, and opening the app within the hour then did
  /// nothing about it (Tengbo, 2026-12-29: "锁屏还在 但是灵动岛没了"). Half a minute, so that iPhone's and Flutter's own calls at one opening
  /// start it once.
  private static let restartAfter: TimeInterval = 30
  /// The last stretch before the goal, when the words count down (before it they say "Goal at 11:00").
  private static let nearSpan: TimeInterval = 4 * 3600
  /// the last hour: the small island counts down in minutes and seconds
  private static let hourSpan: TimeInterval = 3600
  private static var opened: NSObjectProtocol?
  private static var leaving: NSObjectProtocol?
  /// One update at a time: the app opening, Flutter's own call and a tick can arrive together, and two at once would each
  /// start a new Live Activity.
  @MainActor private static var queue: Task<Void, Never>?

  static func register(with registrar: FlutterPluginRegistrar) {
    registrar.addMethodCallDelegate(LiveFast(), channel: FlutterMethodChannel(name: "app.fasting/live", binaryMessenger: registrar.messenger()))
    // the app came to the front: the moment iPhone allows a new Live Activity
    opened = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
      guard #available(iOS 16.2, *) else { return }
      Task { @MainActor in
        await LiveFast.run(start: true, fresh: true)
        LiveFast.scheduleRefresh()
      }
    }
    // about to leave the app, still at the front (0.342.1; Tengbo, 2026-12-29: "为啥刚才退出轻伴的时候 灵动岛没了"): the last
    // moment a new one may start. The one try at opening can fail, and iPhone can end one (its 8 hours) while the app is open
    leaving = NotificationCenter.default.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in
      guard #available(iOS 16.2, *) else { return }
      Task { @MainActor in
        guard !LiveFast.showing else { return }
        await LiveFast.run(start: true)
        LiveFast.scheduleRefresh()
      }
    }
  }

  /// Whether a Live Activity of the fast stands on the phone now.
  @available(iOS 16.2, *)
  private static var showing: Bool {
    Activity<LightlyFastAttributes>.activities.contains { $0.activityState == .active || $0.activityState == .stale }
  }

  /// Runs [apply] after any update still going.
  @available(iOS 16.2, *)
  @MainActor
  static func run(start: Bool, fresh: Bool = false) async {
    let before = queue
    let next = Task { @MainActor in
      await before?.value
      await LiveFast.apply(start: start, fresh: fresh)
    }
    queue = next
    await next.value
  }

  /// Called from application(_:didFinishLaunchingWithOptions:), before launch ends, as iPhone requires.
  static func registerBackground() {
    BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshTask, using: nil) { task in
      guard let task = task as? BGAppRefreshTask else { return }
      task.expirationHandler = { task.setTaskCompleted(success: false) }
      guard #available(iOS 16.2, *) else {
        task.setTaskCompleted(success: true)
        return
      }
      Task { @MainActor in
        await LiveFast.run(start: false)
        LiveFast.scheduleRefresh()
        task.setTaskCompleted(success: true)
      }
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 16.2, *) else {
      result(nil) // an older iPhone: no Live Activities
      return
    }
    let args = call.arguments as? [String: Any] ?? [:]
    Task { @MainActor in
      switch call.method {
      case "show":
        // only plain numbers, strings and lists: safe to keep as they came
        var saved = args
        saved.removeValue(forKey: "fresh")
        UserDefaults.standard.set(saved, forKey: LiveFast.fastKey)
        await LiveFast.run(start: true, fresh: args["fresh"] as? Bool ?? false)
        LiveFast.scheduleRefresh()
      case "tick":
        // comes every minute while the app is open: one that is missing is started again
        await LiveFast.run(start: UIApplication.shared.applicationState == .active)
      case "end":
        await LiveFast.end(args)
      case "clear":
        await LiveFast.clear()
      default:
        result(FlutterMethodNotImplemented)
        return
      }
      result(nil)
    }
  }

  // MARK: the saved fast

  private struct Fast {
    let start: Date
    let goal: Date
    let goalH: Double
    let lang: String
    /// a Ramadan fast: Ramadan's words (Fajr, Iftar)
    let ram: Bool
    let sky: [[Double]]
    /// when the flame of "Your body now" lights (12 hours in); nil on a plan that never reaches it, in Care mode, in Ramadan
    let flame: Date?
    /// where the stage signs sit on the line, 0 to 1 (-1: not on this plan); empty where there are none (back in 0.250.0)
    let marks: [Double]
    /// the eating window (0.212.0): start = the last fast's end, goal = the planned start of the next fast
    let win: Bool
    /// the eating window's last fast: its hours, and how full it made the moon (0 to 1)
    let lastH: Double?
    let lastP: Double
    /// when "Time to fast" goes: the fast it leads to would have reached its goal
    let until: Date?
  }

  private static func ms(_ v: Any?) -> Date? {
    guard let n = v as? NSNumber else { return nil }
    return Date(timeIntervalSince1970: n.doubleValue / 1000)
  }

  private static var saved: Fast? {
    guard let d = UserDefaults.standard.dictionary(forKey: fastKey),
          let start = ms(d["start"]), let goal = ms(d["goal"]) else { return nil }
    let sky = (d["sky"] as? [[NSNumber]] ?? []).map { $0.map(\.doubleValue) }
    return Fast(start: start, goal: goal, goalH: (d["goalH"] as? NSNumber)?.doubleValue ?? 16,
                lang: d["lang"] as? String ?? "en", ram: d["ram"] as? Bool ?? false, sky: sky, flame: ms(d["flame"]),
                marks: (d["marks"] as? [NSNumber] ?? []).map(\.doubleValue),
                win: d["win"] as? Bool ?? false,
                lastH: (d["lastH"] as? NSNumber)?.doubleValue, lastP: (d["lastP"] as? NSNumber)?.doubleValue ?? 1, until: ms(d["until"]))
  }

  /// Sun between the last sunrise and the next sunset, from the turns the app sent (polar day or night: the one marker).
  private static func sun(_ f: Fast, at now: Date) -> Bool {
    let t = now.timeIntervalSince1970 * 1000
    if let last = f.sky.last(where: { $0.count == 2 && $0[0] <= t }) { return last[1] == 1 }
    let h = Calendar.current.component(.hour, from: now)
    return h >= 6 && h < 18
  }

  @available(iOS 16.2, *)
  private static func state(_ f: Fast, at now: Date) -> LightlyFastAttributes.ContentState {
    if f.win {
      // the moon rests as the last fast left it; the one redraw of its own is at the planned start ("Time to fast")
      return .init(progress: min(max(f.lastP, 0), 1), sun: sun(f, at: now), reached: now >= f.goal, ended: nil,
                   near: nil, goalSun: nil, lit: nil, next: f.goal > now ? 4 : 0, marks: nil, hour: nil)
    }
    let total = f.goal.timeIntervalSince(f.start)
    let p = total > 0 ? now.timeIntervalSince(f.start) / total : 1
    // what the phone's one redraw of its own will stand for (two moments can fall together: on a 16 hour plan the flame
    // lights as the last 4 hours begin)
    var next = 0
    if let d = staleDate(f, at: now) {
      func at(_ x: Date?) -> Bool { x.map { abs($0.timeIntervalSince(d)) < 1 } ?? false }
      if at(f.flame) { next |= 1 }
      if at(f.goal.addingTimeInterval(-nearSpan)) { next |= 2 }
      if at(f.goal) { next |= 4 }
      if at(f.goal.addingTimeInterval(-hourSpan)) { next |= 8 }
    }
    return .init(progress: min(max(p, 0), 1), sun: sun(f, at: now), reached: now >= f.goal, ended: nil,
                 near: f.goal.timeIntervalSince(now) <= nearSpan, goalSun: sun(f, at: f.goal),
                 lit: f.flame.map { now >= $0 }, next: next, marks: f.marks.isEmpty ? nil : f.marks,
                 hour: f.goal.timeIntervalSince(now) <= hourSpan)
  }

  /// When iPhone should redraw by itself (it does so once, when the content goes stale): at the next of the moment the
  /// flame lights (12 hours in), the start of the last 4 hours, the start of the last hour, and the goal. The content says
  /// which (`next`). From the last hour on, the goal waits for the app or its background refresh (Tengbo chose "switch
  /// by itself" over a server, 2026-12-04): until then the small island's countdown runs on past 0:00.
  private static func staleDate(_ f: Fast, at now: Date) -> Date? {
    guard f.goal > now else { return nil }
    if f.win { return f.goal }
    return ([f.flame, f.goal.addingTimeInterval(-nearSpan), f.goal.addingTimeInterval(-hourSpan), f.goal] as [Date?])
      .compactMap { $0 }.filter { $0 > now }.min()
  }

  private static var began: [String: Double] {
    get { UserDefaults.standard.dictionary(forKey: beganKey) as? [String: Double] ?? [:] }
    set { UserDefaults.standard.set(newValue, forKey: beganKey) }
  }

  // MARK: showing it

  /// Brings the Live Activity up to date. [start]: the app is open and may start a new one (iPhone allows that only in the
  /// foreground). [fresh]: the app just opened, so the Live Activity is replaced with a new one (a fresh
  /// 8 hours). One whose start was not noted is replaced too, since its age is unknown.
  @available(iOS 16.2, *)
  @MainActor
  private static func apply(start mayStart: Bool, fresh: Bool = false, retry: Bool = true) async {
    guard let f = saved else { return }
    let now = Date()
    // the eating window's "Time to fast" goes once the fast it leads to would have reached its goal
    if f.win, let until = f.until, now >= until { return await clear() }
    let st = state(f, at: now)
    let live = Activity<LightlyFastAttributes>.activities.filter { $0.activityState == .active || $0.activityState == .stale }
    let mine = live.filter { $0.attributes.start == f.start && $0.attributes.goal == f.goal && $0.attributes.lang == f.lang && $0.attributes.goalH == f.goalH && ($0.attributes.ram ?? false) == f.ram && ($0.attributes.win ?? false) == f.win }
    // a different fast, or the goal or language changed (the attributes cannot change): those go at once
    for a in live where !mine.contains(where: { $0.id == a.id }) {
      await a.end(nil, dismissalPolicy: .immediate)
    }
    let content = ActivityContent(state: st, staleDate: staleDate(f, at: now))
    var current = mine.first
    if let a = current, fresh, now.timeIntervalSince1970 - (began[a.id] ?? 0) > restartAfter {
      current = nil // started over below, then the old one goes
    }
    if current == nil {
      guard mayStart, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
      // ones iPhone already ended (its 8 hours) can stay on the Lock Screen for hours: clear them first
      for a in Activity<LightlyFastAttributes>.activities where a.activityState == .ended {
        await a.end(nil, dismissalPolicy: .immediate)
      }
      do {
        let a = try Activity.request(attributes: LightlyFastAttributes(start: f.start, goal: f.goal, goalH: f.goalH, lang: f.lang, ram: f.ram,
                                                                          win: f.win ? true : nil, lastH: f.win ? f.lastH : nil,
                                                                          flame: f.win ? nil : f.flame),
                                     content: content, pushType: nil)
        var b = began.filter { id, _ in Activity<LightlyFastAttributes>.activities.contains { $0.id == id } }
        b[a.id] = now.timeIntervalSince1970
        began = b
        // a Live Activity that starts after the goal shows it already: no alert for it
        if st.reached && !f.win { UserDefaults.standard.set(f.start.timeIntervalSince1970, forKey: alertedKey) }
      } catch {
        // the app may still be on its way to the front: one more try a moment later
        guard retry else { return }
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        guard UIApplication.shared.applicationState == .active else { return }
        return await apply(start: mayStart, fresh: fresh, retry: false)
      }
      for a in mine { await a.end(nil, dismissalPolicy: .immediate) }
      return
    }
    guard let a = current else { return }
    let alerted = UserDefaults.standard.double(forKey: alertedKey) == f.start.timeIntervalSince1970
    // the eating window changes to "Time to fast" quietly: no alert, sound or buzz (never a nudge)
    if st.reached && !alerted && !f.win {
      UserDefaults.standard.set(f.start.timeIntervalSince1970, forKey: alertedKey)
      // shown once, and only when the app is not open (in the app, Today shows the goal itself)
      if UIApplication.shared.applicationState != .active {
        let zh = f.lang == "zh"
        let title = f.ram ? (zh ? "开斋时间到" : "Iftar time") : (zh ? "目标达成" : "Goal reached")
        let alert = AlertConfiguration(title: LocalizedStringResource(stringLiteral: title),
                                       body: LocalizedStringResource(stringLiteral: hours(f.goalH, zh: zh)), sound: .default)
        await a.update(content, alertConfiguration: alert)
        return
      }
    }
    await a.update(content)
  }

  private static func hours(_ h: Double, zh: Bool) -> String {
    let n = h == h.rounded() ? String(Int(h)) : String(format: "%.1f", h)
    return zh ? "\(n) 小时" : "\(n) h"
  }

  /// The fast ended and was kept: the Lock Screen shows how long it was for 15 minutes, then it goes.
  @available(iOS 16.2, *)
  @MainActor
  private static func end(_ args: [String: Any]) async {
    UserDefaults.standard.removeObject(forKey: fastKey)
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: refreshTask)
    guard let start = ms(args["start"]), let ended = ms(args["end"]) else { return await clear() }
    for a in Activity<LightlyFastAttributes>.activities {
      if a.attributes.start == start && (a.activityState == .active || a.activityState == .stale) {
        let st = LightlyFastAttributes.ContentState(progress: 1, sun: a.content.state.sun, reached: ended >= a.attributes.goal, ended: ended,
                                                    near: true, goalSun: a.content.state.goalSun)
        await a.end(ActivityContent(state: st, staleDate: nil), dismissalPolicy: .after(Date().addingTimeInterval(15 * 60)))
      } else {
        await a.end(nil, dismissalPolicy: .immediate)
      }
    }
    began = [:]
  }

  /// No fast, or the Me switch is off: nothing on the Lock Screen or the island.
  @available(iOS 16.2, *)
  @MainActor
  private static func clear() async {
    UserDefaults.standard.removeObject(forKey: fastKey)
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: refreshTask)
    for a in Activity<LightlyFastAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) }
    began = [:]
  }

  /// Asks iPhone to wake the app again: at the goal, when its last 4 hours begin, when the flame lights, or in 15 minutes,
  /// whichever is sooner.
  /// iPhone decides when it really runs.
  static func scheduleRefresh() {
    guard #available(iOS 16.2, *), let f = saved else { return }
    // only while a Live Activity is there to update (iPhone ends one after 8 hours; the app starts a new one when it opens)
    guard showing else { return }
    let now = Date()
    if f.win {
      // the eating window: at the planned start ("Time to fast"), then when it goes
      guard let next = [f.goal, f.until].compactMap({ $0 }).filter({ $0 > now }).min() else { return }
      let r = BGAppRefreshTaskRequest(identifier: refreshTask)
      r.earliestBeginDate = next
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: refreshTask)
      try? BGTaskScheduler.shared.submit(r)
      return
    }
    // also at the start of the last 4 hours, so the goal moment can then be set as the next redraw
    let near = f.goal.addingTimeInterval(-nearSpan)
    var next = f.goal > now ? min(f.goal, now.addingTimeInterval(15 * 60)) : now.addingTimeInterval(30 * 60)
    if near > now { next = min(next, near) }
    // and when the last hour begins, so the goal can then be set as the next redraw
    let hour = f.goal.addingTimeInterval(-hourSpan)
    if hour > now { next = min(next, hour) }
    // and when the flame lights
    if let flame = f.flame, flame > now { next = min(next, flame) }
    let r = BGAppRefreshTaskRequest(identifier: refreshTask)
    r.earliestBeginDate = next
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: refreshTask)
    try? BGTaskScheduler.shared.submit(r)
  }
}
