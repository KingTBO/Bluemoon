import AppIntents
import Security
import SwiftUI
import WidgetKit

// The Home Screen and Lock Screen widgets (docs/widgets.md). 轻伴 first (Tengbo, 2026-12-11): "甲 夜空" with "乙"'s 节气
// and its seal, changing every 15 days; in 节后轻断季 the whole widget wears Today's paper (ink moon by night, 金乌 sun by
// day, the seal says 轻伴, the medium one shows the 21 days). Designs: Figma page "10 轻伴 小组件",
// /mnt/project-files/fasting-app/china/widgets/qingban-widgets-final.png. Bluemoon's own views come later (docs/widgets.md):
// until then the widget offers no sizes in Bluemoon, so nothing shows in its gallery.
//
// The app hands over what Today knows (lib/native/home_widgets.dart) through a keychain item the app and this extension
// share; everything else is worked out here from the clock: the time left by the minute (never seconds), the moon's fill,
// day and night from the sunrises and sunsets the app sent, the 节气 and the season on their days.
//
// Rules kept from Bluemoon's design (docs/widgets.md): Start only on the medium widget when nothing runs; no plan name on
// the Lock Screen; nothing changes colour after the goal; the eating window shows a clock time, never a countdown. Since
// 0.233.0 (Tengbo, 2026-12-12, picked "开始直接开始，结束要点两下") 轻伴's medium widget starts a fast without opening the app
// and, while one runs, has 结束: the first tap arms it (「再点一下结束」 for a few seconds, ArmEndIntent below), the second
// ends the fast (WidgetIntents.swift). Bluemoon's widgets keep no End.

// MARK: - What the app sent

/// The app's snapshot, as lib/native/home_widgets.dart writes it (times are milliseconds since 1970).
struct WidgetState {
  struct Spring {
    var from: Date, to: Date, days: Int, lit: Set<Int>, lantern: (Date, Date)?, care: Bool
  }

  var cn = true
  var zh = true
  var first = false
  var start: Date?
  var goal: Date?
  var rest: Double?
  var restUntil: Date?
  var lastMin: Int?
  var next: Date?
  var plan = "16+8"
  var planH = 16
  var quiet = false
  /// Start needs the app (a long plan, or a plan not open yet): the widget's Start opens it instead of acting
  var startApp = false
  /// a Ramadan fast: its goal is Iftar
  var ram = false
  /// sunrises (true) and sunsets (false), oldest first
  var sky: [(Date, Bool)] = []
  /// the 节气 from their first day: (start, name)
  var terms: [(Date, String)] = []
  var spring: Spring?
  /// the stages of "Your body now" inside this fast (0.247.0): when each begins, its sign ("waves", "sugar", "flame")
  /// and its name in the app's language; empty where the app sends none (Care mode, a Ramadan fast, no fast)
  var stages: [(Date, String, String)] = []
  /// the same stages as the two characters 轻伴's red seal says for them (0.267.0): 平稳, 用糖, 燃脂, 生酮
  var seals: [(Date, String)] = []
  /// Care mode: the seal keeps saying 节气 / 轻伴 (Tengbo, 2026-12-15: "关怀模式 就是保留 节气和轻伴")
  var care = false

  static let service = "app.fasting.widgets"

  /// The main app's id: this extension's own without ".LightlyLive" (the item is kept under it, so Bluemoon and 轻伴 on
  /// one phone never read each other's).
  static var appId: String {
    (Bundle.main.bundleIdentifier ?? "app.bluemoon.fasting.LightlyLive").replacingOccurrences(of: ".LightlyLive", with: "")
  }

  /// 轻伴 (the China edition) is built with its own app id, app.bluemoon.fasting.cn.
  static var china: Bool { appId.hasSuffix(".cn") }

  /// The language for a widget that has no state of its own to go by (the gallery's preview, a widget placed before the
  /// app handed anything over): the app's own language as it last told us, else the phone's. 轻伴 is always 中文.
  /// (0.266.0: Bluemoon's preview was 中文 on an English app, because a new state began as 中文.)
  static var appZh: Bool {
    if china { return true }
    if let s = load() { return s.zh }
    return Locale.preferredLanguages.first?.hasPrefix("zh") ?? false
  }

  static func load() -> WidgetState? {
    let q: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: appId,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
    return WidgetState(json: d)
  }

  init() {}

  init?(json: Data) {
    guard let o = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { return nil }
    func date(_ v: Any?) -> Date? { (v as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue / 1000) } }
    cn = (o["ed"] as? String ?? (WidgetState.china ? "cn" : "global")) == "cn"
    zh = (o["lang"] as? String ?? "zh") == "zh"
    first = o["first"] != nil
    start = date(o["start"])
    goal = date(o["goal"])
    rest = (o["rest"] as? NSNumber)?.doubleValue
    restUntil = date(o["restUntil"])
    lastMin = (o["lastMin"] as? NSNumber)?.intValue
    next = date(o["next"])
    plan = o["plan"] as? String ?? plan
    planH = (o["planH"] as? NSNumber)?.intValue ?? planH
    quiet = o["quiet"] != nil
    startApp = o["startApp"] != nil
    ram = o["ram"] != nil
    care = o["care"] != nil
    sky = (o["sky"] as? [[Any]] ?? []).compactMap { e in
      guard e.count == 2, let t = date(e[0]), let k = e[1] as? NSNumber else { return nil }
      return (t, k.intValue == 1)
    }
    terms = (o["terms"] as? [[Any]] ?? []).compactMap { e in
      guard e.count == 2, let t = date(e[0]), let n = e[1] as? String else { return nil }
      return (t, n)
    }
    stages = (o["stages"] as? [[String: Any]] ?? []).compactMap { e in
      guard let t = date(e["at"]), let k = e["k"] as? String, let n = e["n"] as? String else { return nil }
      return (t, k, n)
    }
    seals = (o["stages"] as? [[String: Any]] ?? []).compactMap { e in
      guard let t = date(e["at"]), let w = e["s"] as? String else { return nil }
      return (t, w)
    }
    if let s = o["spring"] as? [String: Any], let f = date(s["from"]), let t = date(s["to"]) {
      var lantern: (Date, Date)?
      if let l = s["lantern"] as? [Any], l.count == 2, let a = date(l[0]), let b = date(l[1]) { lantern = (a, b) }
      spring = Spring(
        from: f, to: t, days: (s["days"] as? NSNumber)?.intValue ?? 21,
        lit: Set((s["lit"] as? [NSNumber] ?? []).map(\.intValue)), lantern: lantern, care: s["care"] != nil)
    }
  }

  /// Night or day at [t]: the last sunrise or sunset before it (no list yet: 6 in the evening to 6 in the morning).
  func night(_ t: Date) -> Bool {
    if let last = sky.last(where: { $0.0 <= t }) { return !last.1 }
    let h = Calendar.current.component(.hour, from: t)
    return h < 6 || h >= 18
  }

  /// The stage of "Your body now" at [t] (the last one begun): its sign and name; nil before the first or with none.
  func stage(_ t: Date) -> (String, String)? {
    stages.last(where: { $0.0 <= t }).map { ($0.1, $0.2) }
  }

  /// What 轻伴's red seal says about the body at [t] (0.267.0; Tengbo, 2026-12-15: the seal "可以用这个来表达你身体的状态",
  /// two characters, widgets only): the stage of "Your body now" while a fast runs (消化 until the first the app sent,
  /// then 平稳, 用糖, 燃脂, 生酮, never one beyond the plan), 达成 past the goal, 进食 in the eating window, 休息 on time
  /// off. Nil where the seal keeps saying 节气 / 轻伴: before a fast (the line already says 准备好了), in Care mode, and
  /// a fast the app sent no stages for.
  func bodySeal(_ t: Date) -> String? {
    guard cn, !care else { return nil }
    switch WidgetPhase.of(self, t) {
    case .fast(_, _, let done, _):
      guard !seals.isEmpty else { return nil }
      return done ? "达成" : (seals.last(where: { $0.0 <= t })?.1 ?? "消化")
    case .eat: return "进食"
    case .quiet: return "休息"
    case .ready: return nil
    }
  }

  /// The 节气 at [t] (the last one begun).
  func term(_ t: Date) -> String {
    terms.last(where: { $0.0 <= t })?.1 ?? terms.first?.1 ?? "立春"
  }

  /// The season at [t], if it is on.
  func season(_ t: Date) -> Spring? {
    guard cn, let s = spring, s.from <= t, t < s.to else { return nil }
    return s
  }

  /// Which day of the season [t] is (1 = the first), counted in the phone's days.
  static func day(_ s: Spring, _ t: Date) -> Int {
    let c = Calendar.current
    return (c.dateComponents([.day], from: c.startOfDay(for: s.from), to: c.startOfDay(for: t)).day ?? 0) + 1
  }

  /// A running fast, 9 hours into 16 in the evening, for the gallery.
  static func sample(_ now: Date = Date()) -> WidgetState {
    var s = WidgetState()
    s.cn = china
    s.zh = appZh
    s.start = now.addingTimeInterval(-9 * 3600 - 48 * 60)
    s.goal = s.start!.addingTimeInterval(16 * 3600)
    let c = Calendar.current, d0 = c.startOfDay(for: now)
    s.sky = [(d0.addingTimeInterval(-6 * 3600), false), (d0.addingTimeInterval(7 * 3600), true), (d0.addingTimeInterval(17 * 3600), false)]
    s.terms = [(d0, "大雪")]
    let zh = s.zh
    s.stages = [(s.start!.addingTimeInterval(4 * 3600), "waves", zh ? "回落平稳" : "Settling"),
                (s.start!.addingTimeInterval(8 * 3600), "sugar", zh ? "动用储存的糖" : "Stored sugar"),
                (s.start!.addingTimeInterval(12 * 3600), "flame", zh ? "燃脂中" : "Fat burning")]
    s.seals = [(s.start!.addingTimeInterval(4 * 3600), "平稳"), (s.start!.addingTimeInterval(8 * 3600), "用糖"),
               (s.start!.addingTimeInterval(12 * 3600), "燃脂")]
    return s
  }
}

// MARK: - What it shows at a moment

enum WidgetPhase {
  /// a running fast: how full the disc is, minutes left (before the goal) or fasted (after)
  case fast(p: Double, left: Int, done: Bool, fasted: Int)
  /// the eating window: the moon rests as full as the last fast left it; the next fast at a clock time
  case eat(p: Double, next: Date)
  /// nothing running: ready for the next (or first) fast
  case ready
  /// time off, a cheat day or Ramadan's days: no Start
  case quiet

  static func of(_ s: WidgetState, _ t: Date) -> WidgetPhase {
    if let a = s.start, let g = s.goal, g > a {
      let p = min(max(t.timeIntervalSince(a) / g.timeIntervalSince(a), 0), 1)
      if t < g { return .fast(p: p, left: Int((g.timeIntervalSince(t) / 60).rounded(.up)), done: false, fasted: 0) }
      return .fast(p: 1, left: 0, done: true, fasted: Int(t.timeIntervalSince(a) / 60))
    }
    if s.quiet { return .quiet }
    if let r = s.rest, let u = s.restUntil, t < u {
      let n = s.next ?? u
      if t < n { return .eat(p: r, next: n) }
    }
    return .ready
  }
}

// MARK: - End, in two taps

/// The first tap on 结束 (轻伴's medium widget): only arms it. Runs here in the widget extension; the widget redraws with
/// 「再点一下结束」, whose tap (EndFastIntent, in the app) ends the fast. Untapped, it falls back after `QBArm.window`.
@available(iOS 17.0, *)
struct ArmEndIntent: AppIntent {
  static var title: LocalizedStringResource = "结束断食"
  static var isDiscoverable = false

  init() {}

  func perform() async throws -> some IntentResult {
    QBArm.set(Date().addingTimeInterval(QBArm.window))
    return .result()
  }
}

enum QBArm {
  static let key = "qb.armEnd"
  /// how long 「再点一下结束」 waits for the second tap
  static let window: TimeInterval = 6
  static func until() -> Date? { UserDefaults.standard.object(forKey: key) as? Date }
  static func set(_ d: Date?) { UserDefaults.standard.set(d, forKey: key) }
  /// armed at `t` for the fast that began at `from` (an arm left from a fast ended and started again within the few
  /// seconds never carries over to the new one)
  static func on(at t: Date, from: Date?) -> Bool {
    guard let u = until(), t < u, u.timeIntervalSince(t) <= window + 1 else { return false }
    return from.map { u.addingTimeInterval(-window) > $0 } ?? false
  }
}

// MARK: - Timeline

struct HomeEntry: TimelineEntry {
  let date: Date
  let s: WidgetState
}

struct HomeProvider: TimelineProvider {
  func placeholder(in context: Context) -> HomeEntry { HomeEntry(date: Date(), s: .sample()) }

  func getSnapshot(in context: Context, completion: @escaping (HomeEntry) -> Void) {
    let now = Date()
    completion(HomeEntry(date: now, s: (context.isPreview ? nil : WidgetState.load()) ?? .sample(now)))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<HomeEntry>) -> Void) {
    let now = Date()
    guard let s = WidgetState.load() else {
      // the app has not been opened since it got its widgets: an idle widget until it hands over its state
      var idle = WidgetState()
      idle.cn = WidgetState.china
      idle.zh = WidgetState.appZh
      completion(Timeline(entries: [HomeEntry(date: now, s: idle)], policy: .after(now.addingTimeInterval(3600))))
      return
    }
    var (dates, end) = HomeProvider.moments(s, from: now)
    // an armed 结束 falls back to 结束 when its few seconds are up
    if let u = QBArm.until(), u > now, u.timeIntervalSince(now) <= QBArm.window + 1 { dates = Array(Set(dates + [u])).sorted() }
    let policy: TimelineReloadPolicy = end.map { TimelineReloadPolicy.after($0) } ?? .atEnd
    completion(Timeline(entries: dates.map { HomeEntry(date: $0, s: s) }, policy: policy))
  }

  /// When the picture changes: every minute while a fast runs (the time left is written in minutes, so the entries sit
  /// on the minute it changes), and at the sunrises and sunsets, the 节气's and the season's days, midnight, the end of
  /// the eating window and the planned start. Returns the moments and when to ask again (nil: after the last one).
  static func moments(_ s: WidgetState, from now: Date) -> ([Date], Date?) {
    var out: [Date] = [now]
    let horizon = now.addingTimeInterval(24 * 3600)
    var events: [Date] = s.sky.map(\.0) + s.terms.map(\.0)
    if let sp = s.spring {
      events += [sp.from, sp.to]
      if let l = sp.lantern { events += [l.0, l.1] }
    }
    if let u = s.restUntil { events.append(u) }
    if let n = s.next { events.append(n) }
    if let g = s.goal { events.append(g) }
    events += s.stages.map(\.0)
    let c = Calendar.current
    var m = c.startOfDay(for: now)
    for _ in 0..<2 {
      m = c.date(byAdding: .day, value: 1, to: m) ?? m.addingTimeInterval(86400)
      events.append(m)
    }
    if let a = s.start, let g = s.goal, g > a {
      // 60 minutes ahead, each entry on the minute the words change, then a fresh timeline
      var t = now
      for _ in 0..<60 {
        let step: Date
        if t < g {
          let left = (g.timeIntervalSince(t) / 60).rounded(.up)
          step = g.addingTimeInterval(-(left - 1) * 60)
        } else {
          let done = (t.timeIntervalSince(a) / 60).rounded(.down)
          step = a.addingTimeInterval((done + 1) * 60)
        }
        out.append(step)
        t = step
      }
      let last = out.last ?? now
      out += events.filter { $0 > now && $0 < last }
      return (Array(Set(out)).sorted(), nil)
    }
    out += events.filter { $0 > now && $0 < horizon }
    out = Array(Set(out)).sorted()
    // ask again after the last moment, and at least every 6 hours
    let again = min(out.last.map { $0.addingTimeInterval(60) } ?? horizon, now.addingTimeInterval(6 * 3600))
    return (out, again)
  }
}

// MARK: - The widget

struct HomeWidget: Widget {
  static let kind = "HomeWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: HomeWidget.kind, provider: HomeProvider()) { e in
      HomeWidgetEntryView(e: e)
    }
    .configurationDisplayName(WidgetState.china ? "轻伴" : "Bluemoon")
    .description(WidgetState.china ? "断食的月亮和剩下的时间，跟着节气换印。" : "Your fast's Moon and the time left.")
    // the same five sizes in both apps: 轻伴's views (QBWidget) and Bluemoon's own (BMWidget, since 0.229.0)
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    .qbMarginsOff()
  }
}

extension WidgetConfiguration {
  /// The widgets draw their own edges (the designs' 14 to 16 points), as on iOS 16.
  func qbMarginsOff() -> some WidgetConfiguration {
    if #available(iOS 17.0, *) {
      return self.contentMarginsDisabled()
    } else {
      return self
    }
  }
}

struct HomeWidgetEntryView: View {
  let e: HomeEntry
  @Environment(\.widgetFamily) private var family

  var body: some View {
    // No animation between entries (Tengbo, 2026-12-12, on a real phone: "they are all very glitching"). Since iOS 17
    // WidgetKit animates every change between timeline entries by default: text with a blurred content transition,
    // pictures cross-faded, views fading in and out. While a fast runs there is an entry every minute, so the time,
    // the Moon's wedge and the lines blurred and faded each minute. Apple's way to turn that off, for this view and
    // everything in it: an identity content transition and transition, and no animation when the entry changes
    // (a Transaction can't do it in a widget).
    QBWidget(s: e.s, t: e.date, family: family, own: false)
      .contentTransition(.identity)
      .transition(.identity)
      .animation(nil, value: e.date)
      // nor when the size changes (the Home Screen's resize handle, iOS 18): iOS's own resize cross-fade may remain
      .animation(nil, value: family)
  }
}

extension View {
  /// The widget's sky or paper as its removable background (iOS 17: StandBy and the tinted Home Screen take it away).
  @ViewBuilder func qbBackground<B: View>(own: Bool, @ViewBuilder _ bg: () -> B) -> some View {
    if own {
      ZStack { bg(); self }
    } else if #available(iOS 17.0, *) {
      self.containerBackground(for: .widget) { bg() }
    } else {
      self.background(bg())
    }
  }
}

// MARK: - 轻伴's look

enum QB {
  static let seal = Color(red: 0xB7 / 255, green: 0x31 / 255, blue: 0x2C / 255)
  static let cream = Color(red: 0xF6 / 255, green: 0xEB / 255, blue: 0xDD / 255)

  /// Noto Serif SC Bold, cut to the characters 轻伴 uses (assets/fonts/QingbanSong-700.ttf): the digits and the seals.
  static func song(_ size: CGFloat) -> Font { .custom("NotoSerifSC-Bold", fixedSize: size) }
  /// Ma Shan Zheng, cut to the 节气 names (assets/fonts/QingbanBrush.ttf).
  static func brush(_ size: CGFloat) -> Font { .custom("MaShanZheng-Regular", fixedSize: size) }
  static func label(_ size: CGFloat, _ w: Font.Weight = .medium) -> Font { .system(size: size, weight: w) }

  static func hex(_ v: UInt32) -> Color {
    Color(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
  }

  /// "4小时12分" with the digits big and the units small, as on Today. 0 hours: "12分".
  static func time(_ minutes: Int, _ size: CGFloat) -> Text {
    let h = minutes / 60, m = minutes % 60
    let u = size * 0.58
    if h == 0 { return Text("\(m)").font(song(size)) + Text("分").font(song(u)) }
    return Text("\(h)").font(song(size)) + Text("小时").font(song(u)) + Text(String(format: "%02d", m)).font(song(size))
      + Text("分").font(song(u))
  }

  /// A plan as the app writes it ("16+8"); the plus is not in the cut Song font, so it comes from New York.
  static func plan(_ p: String, _ size: CGFloat) -> Text {
    let parts = p.split(separator: "+", maxSplits: 1).map(String.init)
    guard parts.count == 2 else { return Text(p).font(song(size)) }
    return Text(parts[0]).font(song(size)) + Text("+").font(.system(size: size * 0.9, weight: .bold, design: .serif))
      + Text(parts[1]).font(song(size))
  }

  static func hm(_ d: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "HH:mm"
    return f.string(from: d)
  }

  /// The time-left words outside the app, shared with Bluemoon's views when they come (docs/widgets.md).
  static func leftWords(_ minutes: Int, zh: Bool) -> String {
    let h = minutes / 60, m = minutes % 60
    if zh { return h == 0 ? "\(m)分" : "\(h)小时\(m)分" }
    return h == 0 ? "\(m) m" : "\(h) h \(m) m"
  }
}

/// The sky or paper at one moment: everyday = Today's own night sky or day sky with the real Moon or Sun; 节后轻断季 =
/// Today's paper (SkyTheme.paperNight / paperDay) with the ink moon or the 金乌 sun (gold, since 0.233.0; it was 朱砂 red).
struct QBLook {
  let night: Bool
  let spring: Bool

  var top: Color { spring ? (night ? QB.hex(0x17171F) : QB.hex(0xF9F4EA)) : (night ? QB.hex(0x0E1430) : QB.hex(0xA9D6F2)) }
  var bottom: Color { spring ? (night ? QB.hex(0x241C22) : QB.hex(0xECDFC8)) : (night ? QB.hex(0x1A2250) : QB.hex(0xE1F0FA)) }
  var ink: Color { spring ? (night ? QB.hex(0xF3EADB) : QB.hex(0x2A221C)) : (night ? .white : QB.hex(0x1C1C1E)) }
  var stars: Double { night ? (spring ? 0.5 : 1) : 0 }
  /// the lit and the unlit picture of the disc (tool/widgets/render_discs: the app's own orb shader, no glow)
  var lit: String { spring ? (night ? "WidgetInkMoon" : "WidgetInkSun") : (night ? "WidgetMoon" : "WidgetSun") }
  var dark: String { lit + "Dark" }
  /// the waiting moon: the whole disc, dim (unlit it vanished at widget size)
  var wait: Double { spring ? 0.32 : 0.26 }
  /// the 21 days' line
  var dayInk: Color { night ? QB.hex(0xE6DCCB) : QB.seal }

  @ViewBuilder var background: some View {
    ZStack {
      LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
      if stars > 0 { QBStars(alpha: stars) }
    }
  }
}

/// A scatter of small stars, the same every time.
struct QBStars: View {
  let alpha: Double
  var body: some View {
    Canvas { g, size in
      var s: UInt32 = 7
      func r() -> Double {
        s = (s &* 9301 &+ 49297) % 233280
        return Double(s) / 233280
      }
      let n = Int(size.width * size.height / 1400)
      for _ in 0..<n {
        let a = (0.25 + r() * 0.55) * alpha, x = r() * size.width, y = r() * size.height, d = 0.5 + r() * 0.9
        g.fill(Path(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)), with: .color(.white.opacity(a)))
      }
    }
  }
}

/// The Moon or the Sun with Today's wedge: the light grows from 12 o'clock, counterclockwise, as the fast goes on.
struct QBOrb: View {
  let look: QBLook
  /// nil = the waiting moon
  let p: Double?

  var body: some View {
    ZStack {
      if let p {
        Image(look.dark).resizable().interpolation(.high)
        if p > 0.001 {
          Image(look.lit).resizable().interpolation(.high).mask(QBOrb.wedge(p))
        }
      } else {
        Image(look.lit).resizable().interpolation(.high).opacity(look.wait)
      }
    }
    .aspectRatio(1, contentMode: .fit)
  }

  /// lit from 12 o'clock back round to where the fast has got to; soft at the moving edge
  static func wedge(_ p: Double) -> AngularGradient {
    if p >= 0.999 { return AngularGradient(colors: [.white, .white], center: .center) }
    let a = 1 - p, e = 0.012
    return AngularGradient(
      gradient: Gradient(stops: [
        .init(color: .clear, location: 0), .init(color: .clear, location: max(0, a - e)),
        .init(color: .white, location: min(1, a + e)), .init(color: .white, location: 1),
      ]),
      center: .center, startAngle: .degrees(-90), endAngle: .degrees(270))
  }
}

/// The red seal, two characters stacked, cream in a fine frame: the body's state while a fast runs, in the eating
/// window and on time off (0.267.0, `WidgetState.bodySeal`; a tap on it opens "Your body now"), otherwise 节气 all year
/// and 轻伴 in the season (0.243.1; it said 轻断, which Tengbo found should be the name).
struct QBSeal: View {
  let text: String
  /// the seal speaks for the body: it opens "Your body now" (Today when nothing runs)
  var forBody: Bool = false
  var body: some View {
    if forBody { Link(destination: Live.bodyURL) { seal } } else { seal }
  }
  private var seal: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 3, style: .continuous).fill(QB.seal)
      RoundedRectangle(cornerRadius: 1.5, style: .continuous).strokeBorder(QB.cream.opacity(0.85), lineWidth: 1).padding(2.5)
      VStack(spacing: 0.5) {
        ForEach(Array(text.enumerated()), id: \.offset) { _, c in
          Text(String(c)).font(QB.song(10.5)).foregroundColor(QB.cream)
        }
      }
    }
    .frame(width: 17, height: 30)
    .widgetAccentable()
  }
}

/// The 节气 written down in brush, one character under the other.
struct QBTerm: View {
  let name: String
  let size: CGFloat
  let ink: Color
  var body: some View {
    VStack(spacing: 0) {
      ForEach(Array(name.enumerated()), id: \.offset) { _, c in
        Text(String(c)).font(QB.brush(size)).foregroundColor(ink).frame(height: size * 1.02)
      }
    }
  }
}

/// A small plum blossom, the season's mark.
struct QBPlum: View {
  let color: Color
  let heart: Color
  var body: some View {
    Canvas { g, size in
      let k = size.width / 24, c = CGPoint(x: size.width / 2, y: size.height / 2)
      for i in 0..<5 {
        let a = Double(i) * 72 * .pi / 180
        let x = c.x + sin(a) * 6 * k, y = c.y - cos(a) * 6 * k, r = 5.2 * k
        g.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(color))
      }
      g.fill(Path(ellipseIn: CGRect(x: c.x - 2.6 * k, y: c.y - 2.6 * k, width: 5.2 * k, height: 5.2 * k)), with: .color(heart))
    }
    .frame(width: 10, height: 10)
  }
}

/// The season's 21 days: red = a day with a fast, faint = not (yet), today ringed.
struct QBDays: View {
  let sp: WidgetState.Spring
  let today: Int
  let night: Bool
  /// the width the row may take: the dots shrink to fit it (21 dots at 5 pt overflowed the medium widget's column and
  /// pushed the 节气 off its right edge)
  var width: CGFloat = 160
  var body: some View {
    let n = CGFloat(max(sp.days, 1))
    let d = min(5, max(3, width / (n + 0.6 * (n - 1))))
    HStack(spacing: d * 0.6) {
      ForEach(1...max(sp.days, 1), id: \.self) { i in
        if i == today {
          Circle().strokeBorder(night ? QB.hex(0xF3EADB) : QB.hex(0x2A221C), lineWidth: d < 4.5 ? 1.1 : 1.3).frame(width: d, height: d)
        } else {
          Circle().fill(sp.lit.contains(i) ? QB.seal : (night ? QB.hex(0xF3EADB).opacity(0.16) : QB.seal.opacity(0.16)))
            .frame(width: d, height: d)
        }
      }
    }
    .fixedSize()
  }
}

// MARK: - The views

struct QBWidget: View {
  let s: WidgetState
  let t: Date
  let family: WidgetFamily
  /// draw the background in the view (the preview app) rather than as the widget's container background
  var own = false
  /// the preview app's say on whether 结束 is armed (nil: what the last tap left, QBArm)
  var armed: Bool? = nil

  var body: some View {
    if !s.cn {
      BMWidget(s: s, t: t, family: family, own: own)
    } else {
      qb
    }
  }

  @ViewBuilder private var qb: some View {
    switch family {
    case .systemMedium: medium.widgetURL(Live.todayURL)
    case .accessoryCircular: QBCircular(s: s, t: t).widgetURL(Live.todayURL)
    case .accessoryRectangular: QBRect(s: s, t: t).widgetURL(Live.todayURL)
    case .accessoryInline: QBInline(s: s, t: t).widgetURL(Live.todayURL)
    default: small.widgetURL(Live.todayURL)
    }
  }

  private var look: QBLook { QBLook(night: s.night(t), spring: s.season(t) != nil) }
  private var phase: WidgetPhase { WidgetPhase.of(s, t) }
  /// the body's state while there is one to tell (0.267.0), else 节气 / 轻伴 in the season
  private var bodySeal: String? { s.bodySeal(t) }
  private var sealText: String { bodySeal ?? (s.season(t) != nil ? "轻伴" : "节气") }

  /// "断食中 · 还剩", or on 元宵 night in the season "今晚元宵 · 还剩"
  private var fastWord: String {
    if let sp = s.season(t), let l = sp.lantern, l.0 <= t, t < l.1, s.night(t) { return "今晚元宵 · 还剩" }
    return "断食中 · 还剩"
  }

  private func orbP(_ ph: WidgetPhase) -> Double? {
    switch ph {
    case .fast(let p, _, _, _): return p
    case .eat(let p, _): return p
    default: return nil
    }
  }

  /// The three lines: what is happening, the big number, and a quiet line under it.
  private func lines(_ big: CGFloat, small: Bool) -> (String, Text, String) {
    switch phase {
    case .fast(_, let left, let done, let fasted):
      // a clock time with a word before it, never "目标 13:35", which reads like a timer (Tengbo, 2026-12-12)
      let g = s.goal.map { (done ? "达成于 " : "结束于 ") + QB.hm($0) } ?? ""
      return done ? ("已到目标 · 已断食", QB.time(fasted, big), g) : (fastWord, QB.time(left, big), g)
    case .eat(_, let next):
      if small { return ("下一次断食", Text(QB.hm(next)).font(QB.song(big)), s.lastMin.map { "上次 \(QB.leftWords($0, zh: true))" } ?? "") }
      return ("进食窗口", Text(QB.hm(next)).font(QB.song(big)), "下一次断食")
    case .ready:
      return (s.first ? "准备开始" : "准备好了", QB.plan(s.plan, big), "\(s.planH) 小时计划")
    case .quiet:
      return ("今天", Text("休息").font(QB.song(big)), "不用断食")
    }
  }

  /// The stage of "Your body now" took the caption's place on the medium widget in 0.248.0 ("🔥 燃脂中 · 还剩"); since
  /// 0.267.0 the seal says it, so 轻伴's caption is "断食中 · 还剩" again (the same word twice was too much). Bluemoon's
  /// medium widget keeps its StageCap.
  private func block(_ big: CGFloat, small: Bool, ink: Color) -> some View {
    let (lab, num, sub) = lines(big, small: small)
    return VStack(alignment: .leading, spacing: 0) {
      Text(lab).font(QB.label(11)).tracking(0.44).opacity(0.72).lineLimit(1)
      num.lineLimit(1).minimumScaleFactor(0.7).padding(.top, 2)
      Text(sub).font(QB.label(12)).opacity(0.72).lineLimit(1).padding(.top, 3)
    }
    .foregroundColor(ink)
  }

  // Small: the disc top right, the 节气 and its seal top left, the three lines at the bottom.
  private var small: some View {
    let lk = look
    return GeometryReader { g in
      let k = g.size.width / 158
      ZStack(alignment: .topLeading) {
        // 70 pt, its bottom at 79 pt: clear of the first line even when it is long ("已到目标 · 已断食", "今晚元宵 · 还剩")
        QBOrb(look: lk, p: orbP(phase))
          .frame(width: 70 * k, height: 70 * k)
          .position(x: g.size.width - 46 * k, y: 44 * k)
        HStack(alignment: .bottom, spacing: 4) {
          QBTerm(name: s.term(t), size: 21, ink: lk.ink)
          QBSeal(text: sealText, forBody: bodySeal != nil)
        }
        .padding(.leading, 15).padding(.top, 14)
        block(24, small: true, ink: lk.ink)
          .padding(.leading, 16).padding(.bottom, 13).padding(.trailing, 10)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
      }
    }
    .qbBackground(own: own) { lk.background }
  }

  // Medium: the disc on the left, the lines in the middle, the 节气 and its seal top right; Start only here, and only
  // when nothing runs (the eating window or ready, never on time off); 结束 at the bottom right while a fast runs.
  private var medium: some View {
    let lk = look, ph = phase
    let end = showsEnd(ph), arm = end && isArmed
    return GeometryReader { g in
      let k = g.size.height / 158
      ZStack(alignment: .topLeading) {
        QBOrb(look: lk, p: orbP(ph))
          .frame(width: 112 * k, height: 112 * k)
          .position(x: 80 * k, y: g.size.height / 2)
        VStack(spacing: 6) {
          QBTerm(name: s.term(t), size: 24, ink: lk.ink)
          QBSeal(text: sealText, forBody: bodySeal != nil)
        }
        .padding(.trailing, 15).padding(.top, 14)
        .frame(maxWidth: .infinity, alignment: .topTrailing)
        VStack(alignment: .leading, spacing: 0) {
          block(34, small: false, ink: lk.ink)
          // armed, 「再点一下结束」 needs the room: the line under the time steps aside for its few seconds
          if !arm { extra(ph, lk, width: max(0, g.size.width - 160 * k - 44 - (end ? 64 : 0))) }
        }
        .padding(.leading, 160 * k).padding(.trailing, 44)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        if end {
          endButton(lk, armed: arm)
            .padding(.trailing, 14).padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
      }
    }
    .qbBackground(own: own) { lk.background }
  }

  private var isArmed: Bool { armed ?? QBArm.on(at: t, from: s.start) }

  /// 结束 shows on the medium widget while a fast runs (iOS 17, where a widget's button can act), never for a Ramadan
  /// fast (it ends at Iftar by itself).
  private func showsEnd(_ ph: WidgetPhase) -> Bool {
    guard case .fast = ph, !s.ram else { return false }
    if armed != nil { return true }
    if #available(iOS 17.0, *) { return true }
    return false
  }

  /// Start may act from the widget unless something needs Today first: a long plan (its check), a plan not open, or a tap
  /// well after the planned time (Today then offers "Start from 20:00"; LiveFast.lateTap is 15 minutes).
  private var startHere: Bool {
    if s.startApp { return false }
    if let n = s.next, t > n.addingTimeInterval(15 * 60), t < n.addingTimeInterval(Double(s.planH) * 3600) { return false }
    return true
  }

  /// Quiet, never red (ending early is never red): a pale capsule; armed, the ink fills it.
  private func endFace(_ lk: QBLook, armed: Bool) -> some View {
    // armed it is narrower (12 pt, 10 pt sides), so it stays right of the line "结束于 18:42" instead of covering its
    // end, as the first simulator pictures showed
    Text(armed ? "再点一下结束" : "结束").font(QB.label(armed ? 12 : 13, .semibold)).tracking(armed ? 0.2 : 0.52)
      .foregroundColor(armed ? lk.top : lk.ink)
      .padding(.horizontal, armed ? 10 : 14).frame(height: armed ? 30 : 32)
      .background(
        Capsule().fill(lk.ink.opacity(armed ? 0.92 : 0.12))
          .overlay(Capsule().strokeBorder(lk.ink.opacity(armed ? 0 : 0.28), lineWidth: 1))
      )
      .widgetAccentable()
  }

  @ViewBuilder private func endButton(_ lk: QBLook, armed: Bool) -> some View {
    if #available(iOS 17.0, *) {
      if armed {
        Button(intent: EndFastIntent()) { endFace(lk, armed: true) }.buttonStyle(.plain)
      } else {
        Button(intent: ArmEndIntent()) { endFace(lk, armed: false) }.buttonStyle(.plain)
      }
    } else {
      endFace(lk, armed: armed)
    }
  }

  private func startFace() -> some View {
    Text("开始断食").font(QB.label(14, .semibold)).tracking(0.56).foregroundColor(QB.cream)
      .padding(.horizontal, 16).frame(height: 34)
      .background(Capsule().fill(QB.seal))
      .widgetAccentable()
  }

  /// Start: right here on iOS 17 (StartFastIntent, in the app), otherwise through the app as before.
  @ViewBuilder private var startButton: some View {
    if #available(iOS 17.0, *), startHere {
      Button(intent: StartFastIntent()) { startFace() }.buttonStyle(.plain)
    } else {
      Link(destination: Live.startURL) { startFace() }
    }
  }

  @ViewBuilder private func extra(_ ph: WidgetPhase, _ lk: QBLook, width: CGFloat) -> some View {
    switch ph {
    case .fast:
      if let sp = s.season(t), !sp.care {
        let n = WidgetState.day(sp, t)
        HStack(spacing: 4) {
          QBPlum(color: QB.seal, heart: QB.cream)
          Text("节后轻断 · 第 \(n) 天").font(QB.label(11, .semibold)).tracking(0.44)
        }
        .foregroundColor(lk.dayInk)
        .padding(.top, 12)
        QBDays(sp: sp, today: n, night: lk.night, width: width).padding(.top, 6)
      }
      // 0.248.0: no fourth line while a fast runs (the stage is the caption; the start time was one line too many)
    case .eat, .ready:
      startButton.padding(.top, 10)
    case .quiet:
      EmptyView()
    }
  }
}

/// The stage of "Your body now" as the medium widget's caption while a fast runs (0.248.0; Tengbo, 2026-12-13: with a
/// fourth line the widget "看着很满", and "Fat burning speeds up" was too long up there, so the caption takes the stage's
/// place with the short words kept for small places: "⬡ STORED SUGAR", "🔥 FAT BURNING" / 燃脂中 · 还剩). The sign and
/// the words in the caption's own quiet type; only the flame has colour. Tapping it opens the sheet in the app (Tengbo
/// picked "A · tap the stage line only"); the rest of the widget opens Today. Until the goal only, never a stage beyond
/// the plan (the app sends none), and "FASTING" until the first stage begins.
struct StageCap: View {
  let kind: String
  let text: Text
  let ink: Color

  var body: some View {
    Link(destination: Live.bodyURL) {
      HStack(spacing: 4) {
        if kind == "flame" {
          FlameIcon(size: 12)
        } else {
          let pen = StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round)
          ZStack {
            SignShape(kind: kind == "sugar" ? .sugar : .waves).stroke(ink, style: pen)
            if kind == "sugar" { SignShape(kind: .sugarIn).stroke(ink.opacity(0.55), style: pen) }
          }
          .frame(width: 11, height: 11)
        }
        text.lineLimit(1).minimumScaleFactor(0.8)
      }
      .foregroundColor(ink)
    }
  }
}

// Lock Screen: iPhone draws these in one colour, so only shape and light tell them apart (no paper, no red). The real
// Moon by night and the Sun by day, a ring for the fast; no plan name.

private func lockOrb(_ s: WidgetState, _ t: Date, _ p: Double?) -> some View {
  QBOrb(look: QBLook(night: s.night(t), spring: false), p: p)
}

struct QBCircular: View {
  let s: WidgetState
  let t: Date
  var body: some View {
    GeometryReader { g in
      let d = min(g.size.width, g.size.height), lw = 3.2 * d / 72
      ZStack {
        AccessoryWidgetBackground()
        Circle().inset(by: lw / 2 + 1.5 * d / 72).stroke(Color.white.opacity(0.28), lineWidth: lw)
        switch WidgetPhase.of(s, t) {
        case .fast(let p, _, _, _):
          Circle().inset(by: lw / 2 + 1.5 * d / 72).trim(from: 0, to: p)
            .stroke(Color.white, style: StrokeStyle(lineWidth: lw, lineCap: .round)).rotationEffect(.degrees(-90))
          lockOrb(s, t, p).frame(width: d * 50 / 72)
        case .eat(_, let next):
          VStack(spacing: d * 0.03) {
            lockOrb(s, t, 1).frame(width: d * 30 / 72)
            Text(QB.hm(next)).font(QB.song(13 * d / 72)).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6)
          }
        default:
          lockOrb(s, t, nil).frame(width: d * 50 / 72)
        }
      }
      .frame(width: d, height: d)
      .position(x: g.size.width / 2, y: g.size.height / 2)
    }
    .qbBackground(own: false) { Color.clear }
  }
}

struct QBRect: View {
  let s: WidgetState
  let t: Date
  var body: some View {
    let ph = WidgetPhase.of(s, t)
    let (top, big, third): (String, Text, String?) = {
      switch ph {
      case .fast(_, let left, let done, let fasted):
        let g = s.goal.map { QB.hm($0) } ?? ""
        let day = s.season(t).flatMap { $0.care ? nil : "节后轻断 · 第 \(WidgetState.day($0, t)) 天" }
        return done
          ? ("达成于 \(g)", Text("已断食 ").font(QB.label(14, .semibold)) + QB.time(fasted, 15), day)
          : ("断食中 · 结束于 \(g)", Text("还剩 ").font(QB.label(14, .semibold)) + QB.time(left, 15), day)
      case .eat(_, let next):
        return ("进食窗口", Text("下一次断食 ").font(QB.label(14, .semibold)) + Text(QB.hm(next)).font(QB.song(15)), nil)
      case .ready:
        return ("轻伴", Text("准备好了").font(QB.label(15, .semibold)), nil)
      case .quiet:
        return ("轻伴", Text("今天休息").font(QB.label(15, .semibold)), nil)
      }
    }()
    let p: Double? = {
      switch ph {
      case .fast(let p, _, _, _): return p
      case .eat: return 1
      default: return nil
      }
    }()
    return HStack(spacing: 8) {
      lockOrb(s, t, p).frame(width: 30, height: 30)
      VStack(alignment: .leading, spacing: 1) {
        Text(top).font(QB.label(11, .semibold)).opacity(0.78).lineLimit(1)
        big.lineLimit(1).minimumScaleFactor(0.75)
        if let third { Text(third).font(QB.label(11)).opacity(0.78).lineLimit(1) }
      }
      Spacer(minLength: 0)
    }
    .foregroundColor(.white)
    .padding(.horizontal, 6)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .background(AccessoryWidgetBackground().clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous)))
    .qbBackground(own: false) { Color.clear }
  }
}

struct QBInline: View {
  let s: WidgetState
  let t: Date
  var body: some View {
    let night = s.night(t)
    let words: String = {
      switch WidgetPhase.of(s, t) {
      case .fast(_, let left, let done, let fasted): return done ? "已断食\(QB.leftWords(fasted, zh: true))" : "还剩\(QB.leftWords(left, zh: true))"
      case .eat(_, let next): return "下一次断食 \(QB.hm(next))"
      case .ready: return "轻伴 · 准备好了"
      case .quiet: return "轻伴 · 今天休息"
      }
    }()
    return HStack(spacing: 4) {
      Image(systemName: night ? "moon.fill" : "sun.max.fill")
      Text(words)
    }
    .qbBackground(own: false) { Color.clear }
  }
}

// MARK: - Bluemoon's look

// Bluemoon's widgets (Tengbo, 2026-12-11: 轻伴's first, then Bluemoon's; designs in Figma "09 Widgets" and
// /mnt/project-files/fasting-app/widgets-v2/): Today's night or day sky with the real Moon or Sun and Today's wedge,
// Instrument Sans, English or 中文 as the app. The same rules as 轻伴's: no End button, Start only on the medium widget
// when nothing runs, minutes never seconds, nothing changes colour after the goal, a clock time in the eating window,
// no plan name on the Lock Screen. Android draws the same two Home Screen widgets (HomeWidgets.kt).

enum BM {
  static let yellow = QB.hex(0xF2C94C)
  static func font(_ size: CGFloat, _ w: Font.Weight = .medium) -> Font {
    .custom(w == .semibold || w == .bold ? "InstrumentSans-SemiBold" : "InstrumentSans-Medium", fixedSize: size)
  }

  static func l(_ s: WidgetState, _ en: String, _ zh: String) -> String { s.zh ? zh : en }

  /// "4 h 12 m" / "4 小时 12 分"
  static func span(_ minutes: Int, zh: Bool) -> String {
    let h = minutes / 60, m = minutes % 60
    if zh { return h == 0 ? "\(m) 分" : "\(h) 小时 \(m) 分" }
    return h == 0 ? "\(m) m" : "\(h) h \(m) m"
  }

  /// before the goal's clock time: "Ends at 02:00", past it "Reached 02:00"; never "Goal 02:00", which reads like a
  /// timer (Tengbo, 2026-12-12, picked "Ends at 13:35")
  static func goalAt(_ s: WidgetState, done: Bool) -> String {
    done ? l(s, "Reached", "达成于") : s.ram ? l(s, "Iftar at", "开斋") : l(s, "Ends at", "结束于")
  }
}

struct BMWidget: View {
  let s: WidgetState
  let t: Date
  let family: WidgetFamily
  var own = false

  var body: some View {
    switch family {
    case .systemMedium: medium.widgetURL(Live.todayURL)
    case .accessoryCircular: BMCircular(s: s, t: t).widgetURL(Live.todayURL)
    case .accessoryRectangular: BMRect(s: s, t: t).widgetURL(Live.todayURL)
    case .accessoryInline: BMInline(s: s, t: t).widgetURL(Live.todayURL)
    default: small.widgetURL(Live.todayURL)
    }
  }

  private var look: QBLook { QBLook(night: s.night(t), spring: false) }
  private var phase: WidgetPhase { WidgetPhase.of(s, t) }

  private var orbP: Double? {
    switch phase {
    case .fast(let p, _, _, _): return p
    case .eat(let p, _): return p
    default: return nil
    }
  }

  /// what is happening (small capitals), the big line and a quiet line under it
  private func lines(medium: Bool) -> (String, String, String) {
    switch phase {
    case .fast(_, let left, let done, let fasted):
      let g = s.goal.map { "\(BM.goalAt(s, done: done)) \(QB.hm($0))" } ?? ""
      let n = BM.span(done ? fasted : left, zh: s.zh)
      let st = medium && !done ? s.stage(t) : nil
      if s.zh { return (done ? "已到目标 · 已断食" : "\(st?.1 ?? "断食中") · 还剩", n, g) }
      if medium { return (done ? "GOAL REACHED" : st?.1.uppercased() ?? "FASTING", n, "\(done ? "fasted" : "left") · \(g)") }
      return (done ? "GOAL REACHED" : "FASTING", done ? "\(n) fasted" : "\(n) left", g)
    case .eat(_, let next):
      if medium { return (BM.l(s, "EATING WINDOW", "进食窗口"), QB.hm(next), BM.l(s, "Next fast", "下一次断食")) }
      let last = s.lastMin.map { BM.l(s, "Last fast \(BM.span($0, zh: false))", "上次 \(BM.span($0, zh: true))") } ?? ""
      return (BM.l(s, "NEXT FAST", "下一次断食"), QB.hm(next), last)
    case .ready:
      return (s.first ? BM.l(s, "FIRST FAST", "首次断食") : BM.l(s, "READY", "准备好了"), s.plan, BM.l(s, "\(s.planH) hours", "\(s.planH) 小时"))
    case .quiet:
      return (BM.l(s, "TODAY", "今天"), BM.l(s, "Rest", "休息"), BM.l(s, "No fast today", "今天不用断食"))
    }
  }

  private func block(big: CGFloat, medium: Bool, ink: Color) -> some View {
    let (cap, num, sub) = lines(medium: medium)
    let capText = Text(cap).font(BM.font(11, .semibold)).tracking(s.zh ? 0.4 : 1.4)
    var stage: (String, String)? { if medium, case .fast(_, _, let done, _) = phase, !done { return s.stage(t) }; return nil }
    return VStack(alignment: .leading, spacing: 0) {
      // the medium widget's caption is the stage of "Your body now" while a fast runs (0.248.0), a link to the sheet
      if let st = stage {
        StageCap(kind: st.0, text: capText, ink: ink).opacity(0.62)
      } else {
        capText.opacity(0.62).lineLimit(1)
      }
      Text(num).font(BM.font(big, medium ? .medium : .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        .padding(.top, medium ? 4 : 3)
      if !sub.isEmpty {
        Text(sub).font(BM.font(medium ? 13 : 12)).opacity(0.7).lineLimit(1).minimumScaleFactor(0.8).padding(.top, medium ? 6 : 3)
      }
    }
    .foregroundColor(ink)
  }

  // Small: the disc top right (centre 114, 44; radius 34, of 158), clear of the three lines bottom left (at 40 its foot
  // ran into the top line, "GOAL REACHED", on the emulator's pictures).
  private var small: some View {
    let lk = look
    return GeometryReader { g in
      let k = g.size.width / 158
      ZStack(alignment: .topLeading) {
        QBOrb(look: lk, p: orbP)
          .frame(width: 68 * k, height: 68 * k)
          .position(x: 114 * k, y: 44 * k)
        block(big: 21, medium: false, ink: lk.ink)
          .padding(.leading, 16).padding(.bottom, 14).padding(.trailing, 12)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
      }
    }
    .qbBackground(own: own) { lk.background }
  }

  // Medium: the disc on the left (centre 84, 79; radius 56), the lines from 160 points; Start only here, and only when
  // nothing runs (the eating window or ready, never on time off).
  private var medium: some View {
    let lk = look, ph = phase
    return GeometryReader { g in
      let k = g.size.height / 158
      ZStack(alignment: .topLeading) {
        QBOrb(look: lk, p: orbP)
          .frame(width: 112 * k, height: 112 * k)
          .position(x: 84 * k, y: g.size.height / 2)
        VStack(alignment: .leading, spacing: 0) {
          block(big: 32, medium: true, ink: lk.ink)
          extra(ph, lk)
        }
        .padding(.leading, 160 * k).padding(.trailing, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      }
    }
    .qbBackground(own: own) { lk.background }
  }

  @ViewBuilder private func extra(_ ph: WidgetPhase, _ lk: QBLook) -> some View {
    switch ph {
    case .fast:
      // 0.248.0: three lines while a fast runs (the stage is the caption; "Started 18:00 · 16:8" was one line too many)
      EmptyView()
    case .eat, .ready:
      Link(destination: Live.startURL) {
        Text(BM.l(s, "Start fast", "开始断食")).font(BM.font(14, .semibold))
          .foregroundColor(lk.night ? QB.hex(0x1A1200) : QB.hex(0xF6E7B0))
          .padding(.horizontal, 14).frame(height: 34)
          .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(lk.night ? BM.yellow : QB.hex(0x1A1200)))
          .widgetAccentable()
      }
      .padding(.top, 12)
    case .quiet:
      EmptyView()
    }
  }
}

// Lock Screen: one tint, so the Moon is its shape and light; a ring for the fast; time left only, no plan name.

struct BMCircular: View {
  let s: WidgetState
  let t: Date
  var body: some View {
    GeometryReader { g in
      let d = min(g.size.width, g.size.height), lw = 3.2 * d / 72
      ZStack {
        AccessoryWidgetBackground()
        Circle().inset(by: lw / 2 + 1.5 * d / 72).stroke(Color.white.opacity(0.28), lineWidth: lw)
        switch WidgetPhase.of(s, t) {
        case .fast(let p, _, _, _):
          Circle().inset(by: lw / 2 + 1.5 * d / 72).trim(from: 0, to: p)
            .stroke(Color.white, style: StrokeStyle(lineWidth: lw, lineCap: .round)).rotationEffect(.degrees(-90))
          lockOrb(s, t, p).frame(width: d * 50 / 72)
        case .eat(_, let next):
          VStack(spacing: d * 0.03) {
            lockOrb(s, t, 1).frame(width: d * 30 / 72)
            Text(QB.hm(next)).font(BM.font(13 * d / 72, .semibold)).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6)
          }
        default:
          lockOrb(s, t, nil).frame(width: d * 50 / 72)
        }
      }
      .frame(width: d, height: d)
      .position(x: g.size.width / 2, y: g.size.height / 2)
    }
    .qbBackground(own: false) { Color.clear }
  }
}

struct BMRect: View {
  let s: WidgetState
  let t: Date
  var body: some View {
    let ph = WidgetPhase.of(s, t)
    let (top, big): (String, String) = {
      switch ph {
      case .fast(_, let left, let done, let fasted):
        // "Ends at 02:00" over "4 h 12 m left"; past the goal "Goal reached" over the hours fasted
        let g = s.goal.map { "\(BM.goalAt(s, done: false)) \(QB.hm($0))" } ?? ""
        return done
          ? (BM.l(s, "Goal reached", "已到目标"), BM.l(s, "\(BM.span(fasted, zh: false)) fasted", "已断食 \(BM.span(fasted, zh: true))"))
          : (g, BM.l(s, "\(BM.span(left, zh: false)) left", "还剩 \(BM.span(left, zh: true))"))
      case .eat(_, let next):
        return (BM.l(s, "Eating window", "进食窗口"), BM.l(s, "Next fast \(QB.hm(next))", "下一次断食 \(QB.hm(next))"))
      case .ready:
        return ("Bluemoon", s.first ? BM.l(s, "First fast", "首次断食") : BM.l(s, "Ready", "准备好了"))
      case .quiet:
        return ("Bluemoon", BM.l(s, "Rest today", "今天休息"))
      }
    }()
    let p: Double? = {
      switch ph {
      case .fast(let p, _, _, _): return p
      case .eat: return 1
      default: return nil
      }
    }()
    return HStack(spacing: 8) {
      lockOrb(s, t, p).frame(width: 30, height: 30)
      VStack(alignment: .leading, spacing: 1) {
        Text(top).font(BM.font(11, .semibold)).opacity(0.78).lineLimit(1).minimumScaleFactor(0.85)
        Text(big).font(BM.font(15, .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.75)
      }
      Spacer(minLength: 0)
    }
    .foregroundColor(.white)
    .padding(.horizontal, 6)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .background(AccessoryWidgetBackground().clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous)))
    .qbBackground(own: false) { Color.clear }
  }
}

struct BMInline: View {
  let s: WidgetState
  let t: Date
  var body: some View {
    let words: String = {
      switch WidgetPhase.of(s, t) {
      case .fast(_, let left, let done, let fasted):
        return done ? BM.l(s, "\(BM.span(fasted, zh: false)) fasted", "已断食 \(BM.span(fasted, zh: true))")
          : BM.l(s, "\(BM.span(left, zh: false)) left", "还剩 \(BM.span(left, zh: true))")
      case .eat(_, let next): return BM.l(s, "Next fast \(QB.hm(next))", "下一次断食 \(QB.hm(next))")
      case .ready: return BM.l(s, "Bluemoon · Ready", "轻伴 · 准备好了")
      case .quiet: return BM.l(s, "Bluemoon · Rest today", "轻伴 · 今天休息")
      }
    }()
    return HStack(spacing: 4) {
      Image(systemName: s.night(t) ? "moon.fill" : "sun.max.fill")
      Text(words)
    }
    .qbBackground(own: false) { Color.clear }
  }
}

// MARK: - The group's widget (0.263.0)

// Tengbo, 2026-12-14: "不打开App也看到朋友", picked "W2 头像" from pictures: the faces of one group in a row, lit for who is
// fasting, with the group's name and one line. A widget of its own beside the fast's. The app hands over the group's
// name and, per person, a picture's name and one of four states (lib/native/group_widget.dart), in a second keychain
// item; never a name, hours, times or days in a row. The extension cannot read the group itself, so after `until`
// (three hours after the app's last look, or midnight) it stops saying who is fasting and shows the faces plainly.

struct GroupState {
  var zh = false
  var name = ""
  var until = Date.distantPast
  /// each person: the picture ("crescent" ...) and f (fasting), r (goal reached), d (fasted today) or n
  var people: [(String, String)] = []

  static func load() -> GroupState? {
    let q: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: WidgetState.service,
      kSecAttrAccount as String: WidgetState.appId + ".group",
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
    return GroupState(json: d)
  }

  init() {}

  init?(json: Data) {
    guard let o = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { return nil }
    zh = (o["lang"] as? String ?? "en") == "zh"
    name = o["name"] as? String ?? ""
    if let u = o["until"] as? NSNumber { until = Date(timeIntervalSince1970: u.doubleValue / 1000) }
    people = (o["people"] as? [[Any]] ?? []).compactMap { e in
      guard e.count == 2, let a = e[0] as? String, let s = e[1] as? String else { return nil }
      return (a, s)
    }
    if people.isEmpty { return nil }
  }

  /// A group of six in the evening, for the gallery.
  static func sample(zh: Bool = WidgetState.appZh) -> GroupState {
    var g = GroupState()
    g.zh = zh
    g.name = zh ? "早起小队" : "Morning crew"
    g.until = Date().addingTimeInterval(3 * 3600)
    g.people = [("crescent", "f"), ("lantern", "r"), ("sunrise", "f"), ("drop", "d"), ("tea", "n"), ("star", "n")]
    return g
  }

  /// The line under the name at `t`: who is fasting while the look is fresh, else how many people.
  func line(_ t: Date, long: Bool) -> String {
    let n = people.count
    if t >= until { return zh ? (WidgetState.china ? "\(n) 位搭子" : "\(n) 位朋友") : (n == 1 ? "1 person" : "\(n) people") }
    let f = people.filter { $0.1 == "f" }.count, r = people.filter { $0.1 == "r" }.count
    if f + r == 0 { return zh ? "现在没人在断食" : "No one fasting right now" }
    if !long || r == 0 || f == 0 {
      if r > 0 && f == 0 && long { return zh ? "\(r) 人已到目标" : "\(r) reached goal" }
      return zh ? "\(f + r) 人断食中" : "\(f + r) fasting now"
    }
    return zh ? "\(f) 人断食中 · \(r) 人已到目标" : "\(f) fasting · \(r) reached goal"
  }
}

struct GroupEntry: TimelineEntry {
  let date: Date
  let g: GroupState?
}

struct GroupProvider: TimelineProvider {
  func placeholder(in context: Context) -> GroupEntry { GroupEntry(date: Date(), g: .sample()) }

  func getSnapshot(in context: Context, completion: @escaping (GroupEntry) -> Void) {
    completion(GroupEntry(date: Date(), g: (context.isPreview ? nil : GroupState.load()) ?? .sample()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<GroupEntry>) -> Void) {
    let now = Date(), g = GroupState.load()
    var entries = [GroupEntry(date: now, g: g)]
    // when the look goes stale the faces stop saying who is fasting
    if let g, g.until > now { entries.append(GroupEntry(date: g.until, g: g)) }
    completion(Timeline(entries: entries, policy: .never))
  }
}

struct GroupWidget: Widget {
  static let kind = "GroupWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: GroupWidget.kind, provider: GroupProvider()) { e in
      GroupWidgetView(g: e.g, t: e.date)
        .contentTransition(.identity)
        .transition(.identity)
        .animation(nil, value: e.date)
    }
    .configurationDisplayName(WidgetState.china ? "搭子" : "Friends")
    .description(WidgetState.china ? "小组里谁在断食，一眼就能看到。" : "See who in your group is fasting.")
    .supportedFamilies([.systemSmall, .systemMedium])
    .qbMarginsOff()
  }
}

/// One person: their picture in a circle; a gold ring while they fast, dim when they are not fasting today.
struct GroupFace: View {
  let pic: String
  let state: String
  let size: CGFloat
  // what an app before 0.329.0 left here, until the app is opened again (avatarOld in lib/core/avatar.dart)
  static let old = ["stars": "star", "tea": "redsun", "drop": "blue4", "eclipse": "moon3"]

  var body: some View {
    let on = state == "f" || state == "r"
    Image("Face_" + (Self.old[pic] ?? pic))
      .resizable()
      .scaledToFill()
      .frame(width: size, height: size)
      .clipShape(Circle())
      .opacity(state == "n" ? 0.34 : 1)
      .padding(3)
      .overlay(Circle().strokeBorder(BM.yellow.opacity(on ? 1 : 0), lineWidth: 1.6))
  }
}

struct GroupWidgetView: View {
  let g: GroupState?
  let t: Date
  var own = false
  var medium: Bool? = nil
  @Environment(\.widgetFamily) private var family

  private var wide: Bool { medium ?? (family == .systemMedium) }
  private var zh: Bool { g?.zh ?? WidgetState.appZh }
  private func font(_ size: CGFloat, _ w: Font.Weight) -> Font { zh ? QB.label(size, w) : BM.font(size, w) }

  /// the people as the widget shows them: stale, everyone plain
  private var faces: [(String, String)] {
    guard let g else { return [] }
    return t >= g.until ? g.people.map { ($0.0, "d") } : g.people
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if g == nil {
        Spacer(minLength: 0)
        Text(zh ? (WidgetState.china ? "搭子" : "朋友") : "FRIENDS").font(font(11, .semibold)).tracking(zh ? 0.4 : 1.4).opacity(0.62)
        Text(zh ? "打开 App 看看小组" : "Open the app to see your group")
          .font(font(wide ? 17 : 15, .semibold)).lineLimit(2).padding(.top, 3)
      } else {
        if wide { line } else { grid }
        Spacer(minLength: 0)
        Text(zh ? g!.name : g!.name.uppercased()).font(font(11, .semibold)).tracking(zh ? 0.4 : 1.4).opacity(0.62).lineLimit(1)
        Text(g!.line(t, long: wide)).font(font(wide ? 17 : 15, .semibold)).lineLimit(1).minimumScaleFactor(0.8).padding(.top, 3)
      }
    }
    .foregroundColor(.white)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .padding(.horizontal, wide ? 16 : 14)
    .padding(.top, 14)
    .padding(.bottom, 14)
    .qbBackground(own: own) { QBLook(night: true, spring: false).background }
    .widgetURL(Live.friendsURL)
  }

  private func row(_ p: [(String, String)], size: CGFloat, gap: CGFloat) -> some View {
    HStack(spacing: gap) {
      ForEach(0..<p.count, id: \.self) { i in GroupFace(pic: p[i].0, state: p[i].1, size: size) }
    }
  }

  /// the wide widget: one row; past six the faces are smaller, and past eight the eighth place says how many more,
  /// so the row (8 x 32 points) fits the narrowest iPhone and never squeezes the margins
  private var line: some View {
    let p = faces, small = p.count > 6, more = p.count > 8 ? p.count - 7 : 0
    return HStack(spacing: small ? 2 : 8) {
      row(more > 0 ? Array(p.prefix(7)) : p, size: small ? 24 : 38, gap: small ? 2 : 8)
      if more > 0 {
        Text("+\(more)").font(BM.font(10, .semibold)).opacity(0.7).frame(width: 30, height: 30)
          .background(Circle().fill(Color.white.opacity(0.12)).padding(3))
      }
    }
  }

  /// the small widget: up to six faces in two rows of three; with more people the sixth place says how many more
  private var grid: some View {
    let p = faces, more = p.count > 6 ? p.count - 5 : 0
    let shown = more > 0 ? Array(p.prefix(5)) : p
    return VStack(alignment: .leading, spacing: 5) {
      row(Array(shown.prefix(3)), size: 30, gap: 6)
      HStack(spacing: 6) {
        if shown.count > 3 { row(Array(shown.dropFirst(3)), size: 30, gap: 6) }
        if more > 0 {
          Text("+\(more)").font(BM.font(12, .semibold)).opacity(0.7).frame(width: 36, height: 36)
            .background(Circle().fill(Color.white.opacity(0.12)).padding(3))
        }
      }
    }
  }
}
