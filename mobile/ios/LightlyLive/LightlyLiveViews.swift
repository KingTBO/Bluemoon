import ActivityKit
import SwiftUI
import WidgetKit

/// A running fast on the Dynamic Island and the Lock Screen (design: https://claude.ai/artifact/F2dir1xPKLEKE5sPhT5iYe,
/// Tengbo's picks 1B wedge disc, 2A End fast opens Today, 3A the goal shown once).
/// Compact: the disc beside the camera, time left on the other side. Minimal: the disc alone. Expanded: the disc, time left,
/// start and goal times and End fast. Lock Screen: the disc, time left and the goal time. After the goal the disc stays full
/// with a thin ring and the time counts up quietly.
struct LightlyLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: LightlyFastAttributes.self) { context in
      LockView(a: context.attributes, s: context.state, stale: context.isStale)
        .activitySystemActionForegroundColor(.primary)
        .widgetURL(Live.todayURL)
    } dynamicIsland: { context in
      let a = context.attributes, s = context.state
      let done = s.reached || context.isStale
      let t = Words(a.lang)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Disc(p: done ? 1 : s.progress, sun: s.sun, unlit: Live.unlitIsland, ring: done)
            .frame(width: 52, height: 52)
            .padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.trailing, priority: 1) {
          VStack(alignment: .trailing, spacing: 2) {
            Text(done ? t.reached : t.left)
              .font(.system(size: 13, weight: .medium))
              .foregroundStyle(Color(white: 0.92).opacity(0.6))
            Live.big(a, done: done)
              .font(.system(size: 34, weight: .semibold))
              .monospacedDigit()
              .foregroundStyle(Live.cream)
              .multilineTextAlignment(.trailing)
              .lineLimit(1)
              .minimumScaleFactor(0.7)
          }
          .frame(maxWidth: .infinity, alignment: .trailing)
          .padding(.trailing, 4)
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack(spacing: 12) {
            Text(done ? t.goalMeta(a) : t.startedEnds(a))
              .font(.system(size: 15, weight: .medium))
              .monospacedDigit()
              .foregroundStyle(Color(white: 0.92).opacity(0.72))
              .lineLimit(1)
              .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            // 2A: opens Today, where ending stays a hold (a pocket tap can never end a fast)
            Link(destination: Live.todayURL) {
              Text(t.end)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .frame(height: 44)
                .background(Capsule().fill(Color.white.opacity(0.16)))
            }
          }
          .padding(.horizontal, 4)
          .padding(.top, 8)
        }
      } compactLeading: {
        Disc(p: done ? 1 : s.progress, sun: s.sun, unlit: Live.unlitIsland, ring: done)
          .frame(width: 23, height: 23)
      } compactTrailing: {
        Live.big(a, done: done)
          .font(.system(size: 15, weight: .semibold))
          .monospacedDigit()
          .foregroundStyle(Live.cream)
          .multilineTextAlignment(.trailing)
          .frame(maxWidth: 64)
      } minimal: {
        Disc(p: done ? 1 : s.progress, sun: s.sun, unlit: Live.unlitIsland, ring: done)
          .frame(width: 23, height: 23)
      }
      .widgetURL(Live.todayURL)
      .keylineTint(Live.cream)
    }
  }
}

/// The Lock Screen card (also the banner on iPhones without the island): 14 pt margins all round.
struct LockView: View {
  let a: LightlyFastAttributes
  let s: LightlyFastAttributes.ContentState
  let stale: Bool
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let t = Words(a.lang)
    let done = s.reached || stale || s.ended != nil
    let unlit = scheme == .dark ? Live.unlitIsland : Color(red: 0xE3 / 255, green: 0xDE / 255, blue: 0xD2 / 255)
    HStack(spacing: 14) {
      Disc(p: done ? 1 : s.progress, sun: s.sun, unlit: unlit, ring: done)
        .frame(width: 56, height: 56)
      VStack(alignment: .leading, spacing: 1) {
        Text(s.ended != nil ? t.fasted : (done ? t.reached : t.left))
          .font(.system(size: 13, weight: .medium))
          .foregroundStyle(.secondary)
        Group {
          if let e = s.ended {
            Text(t.duration(e.timeIntervalSince(a.start)))
          } else {
            Live.big(a, done: done)
          }
        }
        .font(.system(size: s.ended != nil ? 28 : 32, weight: .semibold))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      VStack(alignment: .trailing, spacing: 1) {
        if let e = s.ended {
          Text("\(Live.hm(a.start)) –").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
          Text(Live.hm(e)).font(.system(size: 20, weight: .semibold))
        } else if done {
          Text(t.goal).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
          Text(t.hours(a.goalH)).font(.system(size: 20, weight: .semibold))
        } else {
          Text(t.ends).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
          Text(Live.hm(a.goal)).font(.system(size: 20, weight: .semibold))
        }
      }
      .monospacedDigit()
    }
    .padding(14)
  }
}

/// The disc: Today's 3D moon or sun (pictures rendered from the app's own moon and sun shader, shaders/orb.frag, in
/// Assets.xcassets), lit by a wedge from 12 o'clock, counter-clockwise, as on Today. The unlit part shows the same ball
/// faintly, so even a fast that just started reads as a moon or a sun rather than a dot (Tengbo, 2026-11-29).
/// Full at the goal, and it stays full; a thin ring marks the goal.
struct Disc: View {
  let p: Double
  let sun: Bool
  let unlit: Color
  var ring = false

  var body: some View {
    let ball = Image(sun ? "LiveSun" : "LiveMoon").resizable().interpolation(.high).aspectRatio(1, contentMode: .fit)
    ZStack {
      Circle().fill(unlit)
      ball.saturation(0.3).opacity(0.2)
      ball.mask(Wedge(p: min(max(p, 0), 1)))
      Circle().strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5)
      if ring {
        Circle()
          .stroke((sun ? Color(red: 1, green: 0.816, blue: 0.271) : Color(red: 0.945, green: 0.922, blue: 0.863)).opacity(0.75), lineWidth: 1.2)
          .padding(-2.5)
      }
    }
    .padding(ring ? 2.5 : 0)
  }
}

/// The lit part: a wedge from 12 o'clock going counter-clockwise, a full circle at 1.
struct Wedge: Shape {
  var p: Double
  func path(in r: CGRect) -> Path {
    let c = CGPoint(x: r.midX, y: r.midY), rad = min(r.width, r.height) / 2
    if p >= 1 { return Path(ellipseIn: CGRect(x: c.x - rad, y: c.y - rad, width: rad * 2, height: rad * 2)) }
    var path = Path()
    guard p > 0 else { return path }
    path.move(to: c)
    // with y pointing down, "clockwise: true" turns the other way on screen: counter-clockwise, as on Today
    path.addArc(center: c, radius: rad, startAngle: .degrees(-90), endAngle: .degrees(-90 - 360 * p), clockwise: true)
    path.closeSubpath()
    return path
  }
}

enum Live {
  static let cream = Color(red: 0xF4 / 255, green: 0xEF / 255, blue: 0xE2 / 255)
  static let unlitIsland = Color(red: 0x3A / 255, green: 0x3A / 255, blue: 0x3C / 255)

  /// The app's own link (its id is this extension's id without ".LightlyLive"): Today, where End fast is a hold.
  static var todayURL: URL {
    let id = (Bundle.main.bundleIdentifier ?? "app.lightly.fasting.preview.LightlyLive").replacingOccurrences(of: ".LightlyLive", with: "")
    return URL(string: "\(id)://today")!
  }

  /// The big number: time left until the goal (counting itself down), then time fasted (counting up), as on Today.
  @ViewBuilder static func big(_ a: LightlyFastAttributes, done: Bool) -> some View {
    if done || a.goal <= a.start {
      Text(a.start, style: .timer)
    } else {
      Text(timerInterval: a.start...a.goal, countsDown: true)
    }
  }

  /// 24-hour time, like everywhere in Lightly.
  static func hm(_ d: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "HH:mm"
    return f.string(from: d)
  }
}

/// The app's words in English and Chinese (the same strings as lib/, L(en, zh)).
struct Words {
  let zh: Bool
  init(_ lang: String) { zh = lang == "zh" }
  private func l(_ en: String, _ zh: String) -> String { self.zh ? zh : en }
  var left: String { l("Time left", "剩余时间") }
  var reached: String { l("Goal reached", "目标达成") }
  var ends: String { l("Ends", "结束") }
  var goal: String { l("Goal", "目标") }
  var end: String { l("End fast", "结束断食") }
  var fasted: String { l("Fasted", "已断食") }
  func hours(_ h: Double) -> String {
    let n = h == h.rounded() ? String(Int(h)) : String(format: "%.1f", h)
    return l("\(n) h", "\(n) 小时")
  }
  func startedEnds(_ a: LightlyFastAttributes) -> String {
    l("Started \(Live.hm(a.start)) · Ends \(Live.hm(a.goal))", "\(Live.hm(a.start)) 开始 · \(Live.hm(a.goal)) 结束")
  }
  func goalMeta(_ a: LightlyFastAttributes) -> String {
    l("Goal \(hours(a.goalH)) · reached \(Live.hm(a.goal))", "目标 \(hours(a.goalH)) · \(Live.hm(a.goal)) 达成")
  }
  func duration(_ secs: TimeInterval) -> String {
    let m = max(0, Int(secs / 60)), h = m / 60, mm = m % 60
    return l("\(h) h \(mm) min", "\(h) 小时 \(mm) 分")
  }
}
