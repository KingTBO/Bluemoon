// A stand-in Home Screen and Lock Screen, for pictures (tool/widgets/preview.sh): widgets cannot be placed on a
// simulator's Home Screen from a script, and a branch reaches TestFlight only once merged, so this small app draws the
// widgets' own views (ios/LightlyLive/HomeWidgets.swift, the very file the extension ships) at their real sizes, on a
// wallpaper. It is built by hand on the Mac and never ships. What it cannot show: iPhone's own Lock Screen colouring
// (the accessories are drawn here as they are, white on a dark wallpaper) and the tinted Home Screen of iOS 18.
import SwiftUI
import WidgetKit

@main
struct WidgetPreviewApp: App {
  var body: some Scene {
    WindowGroup {
      Board(look: ProcessInfo.processInfo.environment["WIDGET_LOOK"] ?? "home")
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }
  }
}

/// The moments the pictures show, around now.
enum Sample {
  static let now = Date()
  static let h = 3600.0

  /// night or day for the whole picture, and the 节气
  static func base(night: Bool, term: String = "大雪") -> WidgetState {
    var s = WidgetState()
    s.cn = true
    s.sky = [(now.addingTimeInterval(-2 * h), !night), (now.addingTimeInterval(9 * h), night)]
    s.terms = [(now.addingTimeInterval(-5 * 24 * h), term)]
    return s
  }

  /// a fast [done] hours into [goal]
  static func fast(night: Bool, done: Double, goal: Double = 16, term: String = "大雪") -> WidgetState {
    var s = base(night: night, term: term)
    s.start = now.addingTimeInterval(-done * h)
    s.goal = s.start!.addingTimeInterval(goal * h)
    // the stages inside the plan, as the app sends them (0.247.0); bm() turns the names English
    s.stages = [(4.0, "waves", "回落平稳"), (8.0, "sugar", "动用储存的糖"), (12.0, "flame", "燃脂中")]
      .filter { $0.0 < goal }.map { (s.start!.addingTimeInterval($0.0 * h), $0.1, $0.2) }
    // and what 轻伴's seal says for them (0.267.0)
    s.seals = [(4.0, "平稳"), (8.0, "用糖"), (12.0, "燃脂"), (18.0, "生酮")]
      .filter { $0.0 < goal }.map { (s.start!.addingTimeInterval($0.0 * h), $0.1) }
    return s
  }

  /// the eating window: 16.5 hours fasted, the next fast at 20:00 (or 3 hours from now)
  static func eat(night: Bool, term: String = "大雪") -> WidgetState {
    var s = base(night: night, term: term)
    s.rest = 1
    s.lastMin = 16 * 60 + 30
    let c = Calendar.current
    var next = c.date(bySettingHour: 20, minute: 0, second: 0, of: now)!
    if next <= now { next = now.addingTimeInterval(3 * h) }
    s.next = next
    s.restUntil = next.addingTimeInterval(h)
    return s
  }

  /// a group of [n] for the group's widget
  static func group(_ n: Int, zh: Bool) -> GroupState {
    var g = GroupState.sample(zh: zh)
    let pics = ["crescent", "lantern", "sunrise", "blue4", "redsun", "star", "full", "blue1", "moon3", "crescent"]
    let st = ["f", "r", "f", "d", "n", "n", "f", "n", "d", "n"]
    g.people = (0..<n).map { (pics[$0 % 10], st[$0 % 10]) }
    return g
  }

  /// the app has not looked for three hours: nobody is marked
  static func stale(_ g0: GroupState) -> GroupState { var g = g0; g.until = now.addingTimeInterval(-60); return g }

  /// nobody fasting
  static func quiet(_ g0: GroupState) -> GroupState { var g = g0; g.people = g.people.map { ($0.0, $0.1 == "d" ? "d" : "n") }; return g }

  /// the same moment as Bluemoon shows it (English, or 中文 with [zh])
  static func bm(_ s0: WidgetState, zh: Bool = false) -> WidgetState {
    var s = s0
    s.cn = false
    s.zh = zh
    s.plan = "16:8"
    s.terms = []
    if !zh {
      let en = ["waves": "Settling", "sugar": "Stored sugar", "flame": "Fat burning"]
      s.stages = s.stages.map { ($0.0, $0.1, en[$0.1] ?? $0.2) }
    }
    return s
  }

  /// 节后轻断季 around the sample: day 7 of 21, 元宵 tonight, fasts on days 1, 2, 4, 5 and 6
  static func spring(_ s0: WidgetState) -> WidgetState {
    var s = s0
    s.terms = [(now.addingTimeInterval(-5 * 24 * h), "雨水")]
    let from = Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: now))!
    s.spring = .init(from: from, to: from.addingTimeInterval(21 * 24 * h), days: 21, lit: [1, 2, 4, 5, 6],
                     lantern: (now.addingTimeInterval(-6 * h), now.addingTimeInterval(18 * h)), care: false)
    return s
  }
}

struct Board: View {
  let look: String
  var body: some View {
    ZStack {
      if look == "lock" || look == "bmlock" {
        RadialGradient(colors: [Color(red: 0.23, green: 0.16, blue: 0.17), Color(red: 0.08, green: 0.06, blue: 0.09), .black],
                       center: .bottom, startRadius: 0, endRadius: 900)
      } else if look == "spring" {
        LinearGradient(colors: [QB.hex(0xD9C3A3), QB.hex(0xB58F6C), QB.hex(0x8D6B52)], startPoint: .topLeading, endPoint: .bottomTrailing)
      } else {
        LinearGradient(colors: [QB.hex(0x6C7A8F), QB.hex(0x3B4357), QB.hex(0x2A2F3F)], startPoint: .topLeading, endPoint: .bottomTrailing)
      }
      content.padding(.top, 70)
    }
    .ignoresSafeArea()
  }

  @ViewBuilder var content: some View {
    VStack(spacing: 18) {
      switch look {
      case "home2":
        row(small(Sample.fast(night: true, done: 17.2)), small({ var s = Sample.base(night: false); s.quiet = true; return s }()))
        row(small({ var s = Sample.base(night: true); s.first = true; return s }()), small(Sample.eat(night: false)))
        medium(Sample.base(night: false))
        medium(Sample.fast(night: false, done: 13.9))
      case "spring":
        row(small(Sample.spring(Sample.fast(night: true, done: 11.8))), small(Sample.spring(Sample.fast(night: false, done: 14))))
        row(small(Sample.spring(Sample.eat(night: true))), small(Sample.spring(Sample.base(night: false))))
        medium(Sample.spring(Sample.fast(night: true, done: 11.8)))
        medium(Sample.spring(Sample.eat(night: false)))
      case "buttons":
        // 结束 in two taps (the first arms it: 「再点一下结束」), by night, by day and in 节后轻断季
        medium(Sample.fast(night: true, done: 11.8), armed: false)
        medium(Sample.fast(night: true, done: 11.8), armed: true)
        medium(Sample.fast(night: false, done: 13.9), armed: true)
        medium(Sample.spring(Sample.fast(night: true, done: 11.8)), armed: true)
      case "buttons2":
        medium(Sample.spring(Sample.fast(night: false, done: 14)), armed: false)
        medium(Sample.fast(night: true, done: 17.2), armed: false)
        medium(Sample.eat(night: true))
        medium({ var s = Sample.fast(night: true, done: 11.8); s.ram = true; return s }(), armed: false)
      case "lock":
        HStack(spacing: 14) {
          acc(Sample.fast(night: true, done: 11.8), .accessoryCircular, w: 72, h: 72)
          acc(Sample.eat(night: true), .accessoryCircular, w: 72, h: 72)
          acc(Sample.fast(night: true, done: 16.4), .accessoryCircular, w: 72, h: 72)
          acc(Sample.base(night: true), .accessoryCircular, w: 72, h: 72)
        }
        acc(Sample.fast(night: true, done: 11.8), .accessoryRectangular, w: 172, h: 76)
        acc(Sample.spring(Sample.fast(night: true, done: 11.8)), .accessoryRectangular, w: 172, h: 76)
        acc(Sample.eat(night: true), .accessoryRectangular, w: 172, h: 76)
        acc(Sample.fast(night: false, done: 16.8), .accessoryRectangular, w: 172, h: 76)
        acc(Sample.fast(night: true, done: 11.8), .accessoryInline, w: 240, h: 22)
        acc(Sample.eat(night: true), .accessoryInline, w: 240, h: 22)
      case "group":
        // the group's widget (0.263.0): six people, a full group of ten, a stale look and no group
        row(grp(GroupState.sample(zh: false), false), grp(Sample.group(10, zh: false), false))
        grp(GroupState.sample(zh: false), true)
        grp(Sample.group(10, zh: false), true)
        row(grp(Sample.stale(GroupState.sample(zh: false)), false), grp(nil, false))
      case "group2":
        row(grp(GroupState.sample(zh: true), false), grp(Sample.quiet(GroupState.sample(zh: true)), false))
        grp(GroupState.sample(zh: true), true)
        grp(Sample.quiet(GroupState.sample(zh: false)), true)
        grp(Sample.stale(GroupState.sample(zh: false)), true)
      case "bm":
        row(small(Sample.bm(Sample.fast(night: true, done: 11.8))), small(Sample.bm(Sample.fast(night: false, done: 13.9))))
        row(small(Sample.bm(Sample.eat(night: true))), small(Sample.bm(Sample.base(night: true))))
        medium(Sample.bm(Sample.fast(night: true, done: 11.8)))
        medium(Sample.bm(Sample.eat(night: true)))
      case "bm2":
        row(small(Sample.bm(Sample.fast(night: true, done: 17.2))), small(Sample.bm({ var s = Sample.base(night: false); s.quiet = true; return s }())))
        row(small(Sample.bm({ var s = Sample.base(night: true); s.first = true; return s }())), small(Sample.bm(Sample.fast(night: true, done: 11.8), zh: true)))
        medium(Sample.bm(Sample.eat(night: false)))
        medium(Sample.bm(Sample.fast(night: false, done: 13.9), zh: true))
      case "bmlock":
        HStack(spacing: 14) {
          acc(Sample.bm(Sample.fast(night: true, done: 11.8)), .accessoryCircular, w: 72, h: 72)
          acc(Sample.bm(Sample.eat(night: true)), .accessoryCircular, w: 72, h: 72)
          acc(Sample.bm(Sample.fast(night: true, done: 16.4)), .accessoryCircular, w: 72, h: 72)
          acc(Sample.bm(Sample.base(night: true)), .accessoryCircular, w: 72, h: 72)
        }
        acc(Sample.bm(Sample.fast(night: true, done: 11.8)), .accessoryRectangular, w: 172, h: 76)
        acc(Sample.bm(Sample.fast(night: true, done: 11.8), zh: true), .accessoryRectangular, w: 172, h: 76)
        acc(Sample.bm(Sample.eat(night: true)), .accessoryRectangular, w: 172, h: 76)
        acc(Sample.bm(Sample.fast(night: false, done: 16.8)), .accessoryRectangular, w: 172, h: 76)
        acc(Sample.bm(Sample.fast(night: true, done: 11.8)), .accessoryInline, w: 240, h: 22)
        acc(Sample.bm(Sample.eat(night: true), zh: true), .accessoryInline, w: 240, h: 22)
      default:
        row(small(Sample.fast(night: true, done: 11.8)), small(Sample.fast(night: false, done: 13.9)))
        row(small(Sample.eat(night: true)), small(Sample.base(night: true)))
        medium(Sample.fast(night: true, done: 11.8))
        medium(Sample.eat(night: true))
      }
      Spacer()
    }
  }

  func grp(_ g: GroupState?, _ medium: Bool) -> some View {
    GroupWidgetView(g: g, t: Sample.now, own: true, medium: medium)
      .frame(width: medium ? 338 : 158, height: 158)
      .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
      .shadow(color: .black.opacity(0.22), radius: 9, y: 6)
  }

  func row<A: View, B: View>(_ a: A, _ b: B) -> some View { HStack(spacing: 22) { a; b } }

  func small(_ s: WidgetState) -> some View {
    QBWidget(s: s, t: Sample.now, family: .systemSmall, own: true)
      .frame(width: 158, height: 158)
      .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
      .shadow(color: .black.opacity(0.22), radius: 9, y: 6)
  }

  func medium(_ s: WidgetState, armed: Bool? = nil) -> some View {
    QBWidget(s: s, t: Sample.now, family: .systemMedium, own: true, armed: armed)
      .frame(width: 338, height: 158)
      .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
      .shadow(color: .black.opacity(0.22), radius: 9, y: 6)
  }

  func acc(_ s: WidgetState, _ f: WidgetFamily, w: CGFloat, h: CGFloat) -> some View {
    ZStack {
      // iPhone puts a soft frosted plate under circular and rectangular widgets
      if f == .accessoryCircular { Circle().fill(.white.opacity(0.14)) }
      if f == .accessoryRectangular { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.14)) }
      QBWidget(s: s, t: Sample.now, family: f, own: true).foregroundColor(.white)
    }
    .frame(width: w, height: h)
    .environment(\.colorScheme, .dark)
  }
}
