import ActivityKit
import SwiftUI
import WidgetKit

/// A running fast on the Dynamic Island and the Lock Screen, drawn as a journey (Tengbo's pick "A · Route", 2 Dec 2026,
/// after a flight's Live Activity): a curved line from the time you started to the time you reach your goal, with a dot
/// at each end (Tengbo's pick "A · Two dots" the same day: a sun at one end only looked unbalanced). The line fills by
/// itself while the phone is locked.
/// The words say how long is left ("Goal in 9 hours"), because the goal time already stands at the end of the line.
/// Quiet at the start, louder near the end: with more than 4 hours left the small island shows the goal time; in the
/// last 4 hours it counts down and the time left turns yellow; at the goal the disc is full with a thin ring and the
/// time fasted counts up quietly.
/// End fast opens Today, where ending stays a hold (pick 2A); the goal is shown once (3A).
struct LightlyLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: LightlyFastAttributes.self) { context in
      LockView(a: context.attributes, s: context.state, stale: context.isStale)
        .environment(\.locale, Live.locale(context.attributes.lang))
        .activitySystemActionForegroundColor(.primary)
        .widgetURL(Live.todayURL)
    } dynamicIsland: { context in
      let a = context.attributes, s = context.state
      let ph = Phase(s, stale: context.isStale)
      let done = ph == .done
      let t = Words(a.lang)
      let loc = Live.locale(a.lang)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          HStack(spacing: 7) {
            Disc(p: done ? 1 : s.progress, sun: s.sun, unlit: Live.unlitIsland, ring: done)
              .frame(width: 20, height: 20)
            Text(t.fasting)
              .font(.system(size: 13, weight: .medium))
              .foregroundStyle(Live.dim)
              .lineLimit(1)
          }
          .padding(.leading, 6)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(t.hours(a.goalH))
            .font(.system(size: 13, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(Live.dim)
            .lineLimit(1)
            .padding(.trailing, 6)
        }
        DynamicIslandExpandedRegion(.bottom) {
          // The opened island is at most 160 pt tall and cuts off what does not fit, 13 pt above its bottom edge: with
          // 10 pt between the rows, 6 pt above them and a 44 pt button, the button lost its lowest 6 pt (Tengbo's
          // screenshot, 2 Dec 2026, iPhone 17 Pro Max, measured). These three now take 18 pt less, which clears the
          // cut whether the phone pins the rows to the top or centres them. 38 pt is under the app's 44 pt rule for a
          // button; the island has no more room, and Apple's own island buttons are this size.
          VStack(spacing: 4) {
            HStack(alignment: .center, spacing: 12) {
              RouteEnd(time: Live.hm(a.start), label: t.started, trailing: false)
              Route(a: a, full: done, line: Live.cream, unlit: Live.unlitIsland, rise: 13)
              RouteEnd(time: Live.hm(a.goal), label: t.goal, trailing: true)
            }
            HStack(spacing: 12) {
              Headline(a: a, s: s, phase: ph, t: t, accent: Live.sunYellow)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
              Spacer(minLength: 0)
              // 2A: opens Today, where ending stays a hold (a pocket tap can never end a fast)
              Link(destination: Live.todayURL) {
                Text(t.end)
                  .font(.system(size: 15, weight: .semibold))
                  .foregroundStyle(.white)
                  .padding(.horizontal, 18)
                  .frame(height: 38)
                  .background(Capsule().fill(Color.white.opacity(0.16)))
              }
            }
          }
          .padding(.horizontal, 6)
          .environment(\.locale, loc)
        }
      } compactLeading: {
        Disc(p: done ? 1 : s.progress, sun: s.sun, unlit: Live.unlitIsland, ring: done)
          .frame(width: 23, height: 23)
      } compactTrailing: {
        // far from the goal: the goal time, nothing ticking. Near it: the countdown, in yellow. After it: time fasted.
        Group {
          if ph == .far {
            Text(Live.hm(a.goal))
          } else {
            Live.big(a, done: done)
          }
        }
        .font(.system(size: 15, weight: .semibold))
        .monospacedDigit()
        .foregroundStyle(ph == .near ? Live.sunYellow : Live.cream)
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

/// Where the fast is on its way. The phone changes the picture by itself only once (when the content goes stale), so the
/// app sets that moment to the start of the last 4 hours while the goal is far, and to the goal once it is near.
enum Phase {
  case far, near, done

  init(_ s: LightlyFastAttributes.ContentState, stale: Bool) {
    let near = s.near ?? true // content from before this design went stale at the goal
    if s.reached || s.ended != nil || (near && stale) {
      self = .done
    } else if near || stale {
      self = .near
    } else {
      self = .far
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
    let ph = Phase(s, stale: stale)
    let done = ph == .done
    let dark = scheme == .dark
    let unlit = dark ? Live.unlitIsland : Color(red: 0xE3 / 255, green: 0xDE / 255, blue: 0xD2 / 255)
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 7) {
        Disc(p: done ? 1 : s.progress, sun: s.sun, unlit: unlit, ring: done)
          .frame(width: 18, height: 18)
        Text(t.fasting)
          .font(.system(size: 13, weight: .medium))
          .foregroundStyle(.secondary)
        Spacer(minLength: 8)
        Text(t.hours(a.goalH))
          .font(.system(size: 13, weight: .medium))
          .monospacedDigit()
          .foregroundStyle(.secondary)
      }
      Headline(a: a, s: s, phase: ph, t: t, accent: dark ? Live.sunYellow : Live.amber)
        .font(.system(size: 22, weight: .semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.top, 6)
      Route(a: a, full: done, line: dark ? Live.cream : Color.primary, unlit: unlit, rise: 16)
        .padding(.top, 8)
      HStack(alignment: .firstTextBaseline, spacing: 5) {
        Text(Live.hm(a.start)).font(.system(size: 15, weight: .semibold))
        Text(t.started).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
        Spacer(minLength: 8)
        Text(s.ended != nil ? t.ended : t.goal).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
        Text(Live.hm(s.ended ?? a.goal)).font(.system(size: 15, weight: .semibold))
      }
      .monospacedDigit()
      .lineLimit(1)
      .padding(.top, 4)
    }
    .padding(14)
  }
}

/// The words that lead: how long until the goal (in yellow once it is near), then that it is reached.
struct Headline: View {
  let a: LightlyFastAttributes
  let s: LightlyFastAttributes.ContentState
  let phase: Phase
  let t: Words
  let accent: Color

  var body: some View {
    if let e = s.ended {
      Text(t.fastedFor(e.timeIntervalSince(a.start))).monospacedDigit()
    } else if phase == .done {
      Text(t.reached)
    } else {
      Live.goalIn(a, t: t, accent: phase == .near ? accent : nil)
    }
  }
}

/// One end of the journey in the opened island: the time, and under it what it is.
struct RouteEnd: View {
  let time: String
  let label: String
  let trailing: Bool

  var body: some View {
    VStack(alignment: trailing ? .trailing : .leading, spacing: 0) {
      Text(time)
        .font(.system(size: 26, weight: .semibold))
        .monospacedDigit()
        .foregroundStyle(.white)
      Text(label)
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(Live.dim)
    }
    .lineLimit(1)
    .fixedSize()
  }
}

/// The journey: a curved line from a dot where the fast started to a dot at the goal. The lit part grows by itself
/// until the goal (iPhone moves it while locked).
/// iPhone only moves its own straight progress bar, and a custom-drawn bar stands still, so the curve is that bar made
/// tall and seen through a curved slot: where the bar is filled the curve is lit. The bar is laid in thin rows, each cut
/// to its own strip, so nothing overlaps and a row that sits a point off still covers its strip. The faint curve under
/// it is the whole way, and stays even if the phone does not draw the bar.
struct Route: View {
  let a: LightlyFastAttributes
  let full: Bool
  let line: Color
  let unlit: Color
  /// how far the middle of the line lifts above its ends
  let rise: CGFloat

  private let dot: CGFloat = 8
  private let row: CGFloat = 4

  var body: some View {
    let curve = ArcLine(inset: dot / 2).stroke(style: StrokeStyle(lineWidth: 4, lineCap: .round))
    let height = rise + dot
    ZStack {
      curve.fill(unlit)
      Group {
        if full || a.goal <= a.start {
          Rectangle().fill(line)
        } else {
          VStack(spacing: 0) {
            ForEach(0..<Int((height / row).rounded(.up)), id: \.self) { _ in
              ProgressView(timerInterval: a.start...a.goal, countsDown: false, label: { EmptyView() }, currentValueLabel: { EmptyView() })
                .progressViewStyle(.linear)
                .tint(line)
                .scaleEffect(x: 1, y: 4, anchor: .center)
                .frame(height: row)
                .clipped()
            }
          }
        }
      }
      // the bar starts and ends where the curve does, at the middle of the dots
      .padding(.horizontal, dot / 2)
      .frame(height: height)
      .mask(curve)
      HStack(spacing: 0) {
        Circle().fill(line).frame(width: dot, height: dot)
        Spacer(minLength: 0)
        Circle().fill(line).frame(width: dot, height: dot)
      }
      .frame(height: height, alignment: .bottom)
    }
    .frame(height: height)
  }
}

/// The curve of the journey: both ends at the bottom, the middle lifted to the top, kept `inset` inside the frame so
/// the stroke and the dots at its ends fit.
struct ArcLine: Shape {
  let inset: CGFloat

  func path(in r: CGRect) -> Path {
    let y = r.maxY - inset, top = r.minY + inset
    var p = Path()
    p.move(to: CGPoint(x: r.minX + inset, y: y))
    // a quadratic curve passes halfway between its ends and its control point
    p.addQuadCurve(to: CGPoint(x: r.maxX - inset, y: y), control: CGPoint(x: r.midX, y: 2 * top - y))
    return p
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
  /// the countdown's colour: the sun's yellow on the black island and a dark Lock Screen, a deep amber on a light one
  static let sunYellow = Color(red: 1, green: 0xD0 / 255, blue: 0x45 / 255)
  static let amber = Color(red: 0x8A / 255, green: 0x5A / 255, blue: 0)
  static let dim = Color(white: 0.92).opacity(0.6)

  /// The app's own language for the phone's time words ("in 3 hours", "3小时后"), whatever the phone is set to.
  static func locale(_ lang: String) -> Locale { Locale(identifier: lang == "zh" ? "zh-Hans" : "en") }

  /// The app's own link (its id is this extension's id without ".LightlyLive"): Today, where End fast is a hold.
  static var todayURL: URL {
    let id = (Bundle.main.bundleIdentifier ?? "app.bluemoon.fasting.LightlyLive").replacingOccurrences(of: ".LightlyLive", with: "")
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

  /// "Goal in 3 hours", counting by itself; the time left takes `accent` once the goal is near. On iOS 18 the phone
  /// words it ("in 9 hours", "in 45 minutes", and "5 minutes ago" if the goal passes before the app can say "Goal
  /// reached"); older iPhones say "5 hr, 12 min" while the goal is far and count down in digits when it is near.
  @ViewBuilder static func goalIn(_ a: LightlyFastAttributes, t: Words, accent: Color?) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 0) {
      if #available(iOS 18.0, *) {
        if !t.zh { Text(t.goalWord) }
        if let accent {
          Text(.currentDate, format: .reference(to: a.goal)).foregroundStyle(accent)
        } else {
          Text(.currentDate, format: .reference(to: a.goal))
        }
        if t.zh { Text(t.goalWord) }
      } else {
        Text(t.goalInDigits)
        if let accent {
          Live.big(a, done: false).monospacedDigit().foregroundStyle(accent)
        } else {
          Text(a.goal, style: .relative).monospacedDigit()
        }
      }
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
  var reached: String { l("Goal reached", "目标达成") }
  var goal: String { l("Goal", "目标") }
  var end: String { l("End fast", "结束断食") }
  var fasted: String { l("Fasted", "已断食") }
  var fasting: String { l("Fasting", "断食中") }
  var started: String { l("Started", "开始") }
  var ended: String { l("Ended", "结束") }
  /// before the phone's "in 3 hours" in English, after its "3小时后" in Chinese
  var goalWord: String { l("Goal ", "达成目标") }
  var goalInDigits: String { l("Goal in ", "距目标 ") }
  func fastedFor(_ secs: TimeInterval) -> String { l("Fasted \(duration(secs))", "已断食 \(duration(secs))") }
  func hours(_ h: Double) -> String {
    let n = h == h.rounded() ? String(Int(h)) : String(format: "%.1f", h)
    return l("\(n) h", "\(n) 小时")
  }
  func duration(_ secs: TimeInterval) -> String {
    let m = max(0, Int(secs / 60)), h = m / 60, mm = m % 60
    return l("\(h) h \(mm) min", "\(h) 小时 \(mm) 分")
  }
}
