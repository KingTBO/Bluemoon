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
/// "Your body now" comes along (Tengbo's pick "B", 3 Dec 2026, redone 0.247.0 with Tengbo, 13 Dec 2026: the three
/// signs under the line were too small to read, and the stage should be said as a clock time, the way the goal is):
/// before 12 hours the title says "Fasting · Fat burning from 09:14", from 12 hours the flame and "Fat burning speeds
/// up" (the app's own words), the three stage signs hang under the line again (0.250.0), and the small island shows the flame
/// inside its ring (0.230.0; beside its time until then). The stage words open "Your body now" in the app (Tengbo
/// picked "A · tap the stage line only"); everything else opens Today. Until the goal only: after it everything is as
/// before. No flame on a plan of 12 hours or less, and none in Care mode or for a Ramadan fast (the app sends none
/// then).
struct LightlyLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: LightlyFastAttributes.self) { context in
      LockOrStand(a: context.attributes, s: context.state, stale: context.isStale)
        .environment(\.locale, Live.locale(context.attributes.lang))
        .activitySystemActionForegroundColor(.primary)
        .widgetURL(Live.todayURL)
    } dynamicIsland: { context in
      let a = context.attributes, s = context.state
      // the eating window (0.212.0): "Next fast 20:00", then "Time to fast" with Start
      if a.win == true { return WindowIsland.island(a: a, s: s, stale: context.isStale) }
      let ph = Phase(s, stale: context.isStale)
      let done = ph == .done
      let lit = Live.lit(s, stale: context.isStale)
      let t = Words(a.lang, ram: a.ram ?? false)
      let loc = Live.locale(a.lang)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          HStack(spacing: 7) {
            Disc(p: done ? 1 : s.progress, sun: s.sun, unlit: Live.unlitIsland, ring: done)
              .frame(width: 20, height: 20)
            TitleWords(lit: lit, from: Live.flameFrom(a, lit: lit, done: done), short: true, t: t, flame: 16, fire: Live.fire, quiet: Live.dim)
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
            // with the signs under it the line sits level with the two times, and the signs with their names: the row
            // is as tall as before (the times and names are taller than the line and its signs). Past the goal the
            // signs stay, the flame lit, until the fast ends (0.250.0).
            let marks = s.ended == nil ? s.marks : nil
            HStack(alignment: marks == nil ? .center : .top, spacing: 12) {
              RouteEnd(time: Live.hm(a.start), label: t.started, trailing: false)
              Route(a: a, full: done, line: Live.cream, unlit: Live.unlitIsland, rise: 13,
                    marks: marks, lit: lit, sign: Live.cream.opacity(0.55))
                .padding(.top, marks == nil ? 0 : 4)
              RouteEnd(time: Live.hm(a.goal), label: done ? t.hit : t.ends, trailing: true)
            }
            HStack(spacing: 12) {
              Headline(a: a, s: s, phase: ph, t: t, accent: Live.sunYellow, won: Live.green)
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
        RingDisc(a: a, s: s, phase: ph, lit: lit)
      } compactTrailing: {
        CompactEnd(a: a, s: s, phase: ph, t: t)
      } minimal: {
        RingDisc(a: a, s: s, phase: ph, lit: lit)
      }
      .widgetURL(Live.todayURL)
      .keylineTint(Live.cream)
    }
  }
}

/// The small island's right side (its own view so the preview app can draw it, tool/standby/preview).
struct CompactEnd: View {
  let a: LightlyFastAttributes
  let s: LightlyFastAttributes.ContentState
  let phase: Phase
  let t: Words
  /// 轻伴 says the time left here (the preview app draws both)
  var cn = Live.china

  var body: some View {
    let ph = phase
    let done = ph == .done
    // Before the goal: the goal time, nothing ticking, in yellow once the goal is near. In the last hour: minutes and
    // seconds counting down (0.153.0, Tengbo, 2026-12-04: "within an hour, we can do the countdown with mins and
    // secs"). After the goal: time fasted. From 12 hours the flame is in the ring on the left (0.230.0). (0.144.0,
    // Tengbo picked "A · Flame and goal time": the short countdown of 0.141.0 came out on a phone as "−3 ho…", iOS
    // writing hours out in words. Under an hour the plain timer style has no hours to write, so it stays "47:12".)
    HStack(spacing: 4) {
      if cn && (ph == .far || ph == .near) {
        // 轻伴 (0.342.0): the time left, counting down by itself (Tengbo, 2026-12-29: "现在的小灵动岛的窗口 显示的是 结束于几点
        // 把它改回成还剩下 多少小时 多少分钟"). With its seconds, as past the goal below and for the same reason: iPhone has no
        // self-moving hours and minutes without them but in words, and "6小时48分钟" is too wide for this side.
        // Bluemoon keeps "Ends 13:35".
        Text(a.goal, style: .timer)
          .multilineTextAlignment(.trailing)
          .frame(maxWidth: 76)
          .accessibilityLabel(Text("\(t.timeLeft) ") + Text(a.goal, style: .relative))
      } else if ph == .far || ph == .near {
        // "Ends 13:35": a word before the clock time, so it is not taken for a timer (Tengbo, 2026-12-12). The
        // flame has moved into the ring on the left to keep this side to one thing.
        Text(t.ends).font(.system(size: 12, weight: .medium)).opacity(0.72)
        Text(Live.hm(a.goal))
      } else if ph == .hour {
        // counts down to the goal and, should the app not get to update it there, on past it
        Text(a.goal, style: .timer)
          .multilineTextAlignment(.trailing)
          .frame(maxWidth: 52)
      } else {
        // past the goal: the time fasted, with its seconds (Tengbo, 2026-12-13, after a version without them: iPhone
        // has no self-moving digit timer that leaves the seconds out, so "还是把秒放在上面吧")
        Live.big(a, done: true)
          .multilineTextAlignment(.trailing)
          .frame(maxWidth: 76)
      }
    }
    .font(.system(size: 15, weight: .semibold))
    .monospacedDigit()
    .lineLimit(1)
    // past the goal the time fasted counts up in green, so it reads apart from the goal time before it (Tengbo,
    // 2026-12-04: "after the goal reached, then timer color shall be green, to make a difference")
    .foregroundStyle(ph == .near || ph == .hour ? Live.sunYellow : done && s.ended == nil ? Live.green : Live.cream)
  }
}

/// Where the fast is on its way. The phone changes the picture by itself only once (when the content goes stale), so the
/// app sets that moment to the next thing that changes the picture (the flame lighting, the start of the last 4 hours,
/// the last hour, the goal) and says in the content which of them it is (`next`).
enum Phase {
  case far, near, hour, done

  init(_ s: LightlyFastAttributes.ContentState, stale: Bool) {
    let near = s.near ?? true // content from before this design went stale at the goal
    // content from before 0.141.0 names no moment: it went stale when the last 4 hours began, then at the goal
    let next = s.next ?? (near ? 4 : 2)
    if s.reached || s.ended != nil || (stale && next & 4 != 0) {
      self = .done
    } else if s.hour == true || (stale && next & 8 != 0) {
      self = .hour
    } else if near || (stale && next & 2 != 0) {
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
    let t = Words(a.lang, ram: a.ram ?? false)
    let ph = Phase(s, stale: stale)
    let done = ph == .done
    let lit = Live.lit(s, stale: stale)
    let dark = scheme == .dark
    let unlit = dark ? Live.unlitIsland : Color(red: 0xE3 / 255, green: 0xDE / 255, blue: 0xD2 / 255)
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 7) {
        Disc(p: done ? 1 : s.progress, sun: s.sun, unlit: unlit, ring: done)
          .frame(width: 18, height: 18)
        TitleWords(lit: lit, from: Live.flameFrom(a, lit: lit, done: done), short: false, t: t, flame: 15,
                   fire: dark ? Live.fire : Live.fireInk, quiet: Color.secondary)
        Spacer(minLength: 8)
        Text(t.hours(a.goalH))
          .font(.system(size: 13, weight: .medium))
          .monospacedDigit()
          .foregroundStyle(.secondary)
      }
      Headline(a: a, s: s, phase: ph, t: t, accent: dark ? Live.sunYellow : Live.amber, won: dark ? Live.green : Live.greenInk)
        .font(.system(size: 22, weight: .semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.top, 6)
      Route(a: a, full: done, line: dark ? Live.cream : Color.primary, unlit: unlit, rise: 16,
            marks: s.ended == nil ? s.marks : nil, lit: lit, sign: dark ? Live.cream.opacity(0.55) : Color.primary.opacity(0.45),
            fire: dark ? Live.fire : Live.fireInk)
        .padding(.top, 8)
      HStack(alignment: .firstTextBaseline, spacing: 5) {
        Text(Live.hm(a.start)).font(.system(size: 15, weight: .semibold))
        Text(t.started).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
        Spacer(minLength: 8)
        Text(s.ended != nil ? t.ended : done ? t.hit : t.endsAt).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
        Text(Live.hm(s.ended ?? a.goal)).font(.system(size: 15, weight: .semibold))
      }
      .monospacedDigit()
      .lineLimit(1)
      .padding(.top, 4)
    }
    .padding(14)
  }
}

/// The small words beside the disc: "Fasting", then "Fasting · Fat burning from 09:14" once the app has sent when the
/// flame lights (`short`, on the opened island: "Fat burning from 09:14" alone, the disc already says a fast runs), and
/// from 12 hours until the goal the flame and "Fat burning speeds up" ("Fat burning" on the opened island). The stage words are a link to "Your body now"
/// in the app (0.247.0, Tengbo picked "A · tap the stage line only"); plain "Fasting" is not.
struct TitleWords: View {
  let lit: Bool
  /// the clock time the flame lights, before it has ("Fat burning from 09:14"); nil: no flame, or lit
  var from: String? = nil
  var short = false
  let t: Words
  /// how tall the flame is
  let flame: CGFloat
  let fire: Color
  let quiet: Color

  var body: some View {
    if lit || from != nil {
      Link(destination: Live.bodyURL) { words }
    } else {
      words
    }
  }

  @ViewBuilder private var words: some View {
    if lit {
      HStack(spacing: 5) {
        FlameIcon(size: flame)
        // the opened island's corner beside the camera holds about 100 pt: "Fat burning speeds up" came out as
        // "Fat burning sp…" on an iPhone 17 Pro Max (Tengbo's screenshot, 0.256.1), so there it says the short
        // "Fat burning" / 燃脂中 (his words for outside the app, 0.141.0); the Lock Screen keeps the app's whole line
        Text(short ? t.burnShort : t.burning)
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(fire)
          .lineLimit(1)
          // the opened island has little room beside the camera on a small iPhone
          .minimumScaleFactor(0.7)
      }
    } else if let from {
      HStack(spacing: 0) {
        if !short {
          Text("\(t.fasting) · ")
            .foregroundStyle(quiet)
        }
        Text(t.burnFrom(from))
          .foregroundStyle(fire)
      }
      .font(.system(size: 13, weight: .medium))
      .monospacedDigit()
      .lineLimit(1)
      .minimumScaleFactor(0.7)
    } else {
      Text(t.fasting)
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(quiet)
        .lineLimit(1)
    }
  }
}

/// The words that lead: how long until the goal (in yellow once it is near), then that it is reached.
struct Headline: View {
  let a: LightlyFastAttributes
  let s: LightlyFastAttributes.ContentState
  let phase: Phase
  let t: Words
  let accent: Color
  /// "Goal reached" is green, like the time that counts up past the goal in the small island
  let won: Color

  var body: some View {
    if let e = s.ended {
      Text(t.fastedFor(e.timeIntervalSince(a.start))).monospacedDigit()
    } else if phase == .done {
      Text(t.reached).foregroundStyle(won)
    } else {
      Live.goalIn(a, t: t, accent: phase == .near || phase == .hour ? accent : nil)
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
  /// where the stage signs sit under the line, 0 to 1 along it (the calm waves, the sugar ring, the flame; -1: not on
  /// this plan); nil for a line without signs. 0.247.0 put a point on the line in their place; they came back in 0.250.0
  /// (Tengbo, 2026-12-13: the point "实在让人不明白 而且很不好看 ... 还是把之前的图标加上来吧")
  var marks: [Double]? = nil
  /// the flame is lit (12 hours in): its sign is the filled flame, before that an outline like the other signs
  var lit = false
  var sign: Color = .secondary
  /// a sign the fast has passed is drawn in the fire's colour, like Today's lit signs (0.251.0, Tengbo, 2026-12-13:
  /// "小组件的图标 pass了之后 也要被点亮"); the ones ahead stay quiet
  var fire: Color = Live.fire

  private let dot: CGFloat = 8
  private let row: CGFloat = 4
  /// the signs hang this far under the line (to their middle), and the line keeps this much room under it for them
  private let drop: CGFloat = 15
  private let room: CGFloat = 14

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
    .overlay {
      if let marks {
        GeometryReader { g in
          // the same curve as ArcLine: it runs evenly from left to right, so a mark's place along it is its x
          let yb = height - dot / 2, lift = height - dot
          // how far the fast has come when the phone draws this (at each update and the one redraw when it goes stale)
          let now = full || a.goal <= a.start ? 1 : Date().timeIntervalSince(a.start) / a.goal.timeIntervalSince(a.start)
          ForEach(Array(marks.prefix(3).enumerated()), id: \.offset) { i, m in
            let s = CGFloat(m)
            if s > 0, s < 1 {
              mark(i, passed: now >= m)
                .position(x: dot / 2 + (g.size.width - dot) * s, y: yb - 4 * lift * s * (1 - s) + drop)
            }
          }
        }
        // the words beside the disc say it; the small signs are a picture
        .accessibilityHidden(true)
      }
    }
    .padding(.bottom, marks == nil ? 0 : room)
  }

  @ViewBuilder private func mark(_ i: Int, passed: Bool) -> some View {
    let pen = StrokeStyle(lineWidth: passed ? 1.6 : 1.35, lineCap: .round, lineJoin: .round)
    let sign = passed ? fire : sign
    switch i {
    case 0:
      SignShape(kind: .waves).stroke(sign, style: pen).frame(width: 13, height: 13)
    case 1:
      ZStack {
        SignShape(kind: .sugar).stroke(sign, style: pen)
        SignShape(kind: .sugarIn).stroke(sign.opacity(0.55), style: pen)
      }
      .frame(width: 13, height: 13)
    default:
      if lit || passed {
        FlameIcon(size: 16)
      } else {
        ZStack {
          SignShape(kind: .flame).stroke(sign, style: pen)
          SignShape(kind: .flameIn).stroke(sign.opacity(0.55), style: pen)
        }
        .frame(width: 13, height: 13)
      }
    }
  }
}

/// The stage signs of "Your body now", the same drawings as the app's (lib/ui/body_signs.dart), in a 24 by 24 box that
/// is fitted to the frame's height and centred in its width.
struct SignShape: Shape {
  enum Kind { case waves, sugar, sugarIn, flame, flameIn }
  let kind: Kind

  func path(in r: CGRect) -> Path {
    var p = Path()
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    func ring(_ a: [CGPoint]) {
      p.move(to: a[0])
      for q in a.dropFirst() { p.addLine(to: q) }
      p.closeSubpath()
    }
    switch kind {
    case .waves:
      // two calm waves
      for dy in [CGFloat(0), 6] {
        p.move(to: pt(3, 9 + dy))
        p.addCurve(to: pt(11, 9 + dy), control1: pt(6, 6 + dy), control2: pt(8, 6 + dy))
        p.addCurve(to: pt(21, 9 + dy), control1: pt(14, 12 + dy), control2: pt(16, 12 + dy))
      }
    case .sugar:
      // the six-sided ring of a sugar
      ring([pt(12, 3), pt(19.5, 7.5), pt(19.5, 16.5), pt(12, 21), pt(4.5, 16.5), pt(4.5, 7.5)])
    case .sugarIn:
      ring([pt(12, 8.5), pt(15.5, 10.5), pt(15.5, 14.5), pt(12, 16.5), pt(8.5, 14.5), pt(8.5, 10.5)])
    case .flame:
      p.move(to: pt(12, 21))
      p.addCurve(to: pt(5.5, 14.7), control1: pt(8.4, 21), control2: pt(5.5, 18.3))
      p.addCurve(to: pt(8.5, 8.5), control1: pt(5.5, 12.1), control2: pt(7.1, 10.4))
      p.addCurve(to: pt(11, 3), control1: pt(9.8, 6.6), control2: pt(10.8, 5))
      p.addCurve(to: pt(18.5, 12.5), control1: pt(14, 4.8), control2: pt(17.5, 8.6))
      p.addCurve(to: pt(12, 21), control1: pt(19.4, 16.8), control2: pt(16.2, 21))
      p.closeSubpath()
    case .flameIn:
      // the flame's heart
      p.move(to: pt(12, 21))
      p.addCurve(to: pt(9, 18), control1: pt(10.3, 21), control2: pt(9, 19.7))
      p.addCurve(to: pt(12, 13), control1: pt(9, 16.4), control2: pt(10.2, 15.4))
      p.addCurve(to: pt(15, 18), control1: pt(13.8, 15.4), control2: pt(15, 16.4))
      p.addCurve(to: pt(12, 21), control1: pt(15, 19.7), control2: pt(13.7, 21))
      p.closeSubpath()
    }
    let k = r.height / 24
    return p.applying(CGAffineTransform(a: k, b: 0, c: 0, d: k, tx: r.midX - 12 * k, ty: r.minY))
  }
}

/// The lit flame of "Your body now": orange with a yellow heart, `size` tall and three quarters as wide.
struct FlameIcon: View {
  let size: CGFloat

  var body: some View {
    ZStack {
      SignShape(kind: .flame).fill(Live.flame)
      SignShape(kind: .flameIn).fill(Live.flameHeart)
    }
    .frame(width: size * 0.75, height: size)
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

/// The small island's moon in a ring that fills by itself, counter-clockwise from 12 like the moon on Today (Tengbo picked
/// "A · Ring", 2026-12-04, wanting progress at a glance beside the goal time): cream, yellow in the last 4 hours, full and
/// green once the goal is reached. iPhone moves only its own progress ring, which fills clockwise, so it is mirrored. The
/// disc inside keeps the wedge of the last update.
struct RingDisc: View {
  let a: LightlyFastAttributes
  let s: LightlyFastAttributes.ContentState
  let phase: Phase
  /// the flame is lit: it takes the Moon's place inside the ring, so the time on the other side stands alone
  var lit = false
  /// Only for the preview app (tool/standby/preview): outside a Live Activity iPhone draws a timed circular progress
  /// view as a spinner, so the preview draws the ring as it stands. Never set in the app.
  static var still = false

  var body: some View {
    let done = phase == .done
    let tint = done ? (s.ended == nil ? Live.green : Live.cream) : phase == .far ? Live.cream : Live.sunYellow
    ZStack {
      if RingDisc.still {
        let p = done || a.goal <= a.start ? 1 : min(max(Date().timeIntervalSince(a.start) / a.goal.timeIntervalSince(a.start), 0), 1)
        Circle().stroke(tint.opacity(0.25), lineWidth: 3).padding(1.5)
        Circle().trim(from: 0, to: p).stroke(tint, style: StrokeStyle(lineWidth: 3, lineCap: .round)).padding(1.5)
          .rotationEffect(.degrees(-90)).scaleEffect(x: -1, y: 1)
      } else {
        Group {
          if done || a.goal <= a.start {
            ProgressView(value: 1)
          } else {
            ProgressView(timerInterval: a.start...a.goal, countsDown: false, label: { EmptyView() }, currentValueLabel: { EmptyView() })
          }
        }
        .progressViewStyle(.circular)
        .tint(tint)
        .scaleEffect(x: -1, y: 1)
      }
      if lit {
        FlameIcon(size: 14)
      } else {
        Disc(p: done ? 1 : s.progress, sun: s.sun, unlit: Live.unlitIsland)
          .padding(5)
      }
    }
    .frame(width: 27, height: 27)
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
  /// StandBy's shadow on the Moon (MoonShadow): multiplied onto the picture, it leaves the seas faintly showing in night blue
  static let moonDark = Color(red: 0.10, green: 0.115, blue: 0.17)
  static let unlitIsland = Color(red: 0x3A / 255, green: 0x3A / 255, blue: 0x3C / 255)
  /// the countdown's colour: the sun's yellow on the black island and a dark Lock Screen, a deep amber on a light one
  static let sunYellow = Color(red: 1, green: 0xD0 / 255, blue: 0x45 / 255)
  static let amber = Color(red: 0x8A / 255, green: 0x5A / 255, blue: 0)
  /// past the goal: the system green on the black island and a dark Lock Screen, its darker text green on a light one
  static let green = Color(red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255)
  static let greenInk = Color(red: 0x24 / 255, green: 0x8A / 255, blue: 0x3D / 255)
  static let dim = Color(white: 0.92).opacity(0.6)
  /// the flame of "Your body now" and its heart (as in lib/ui/body_signs.dart), and its words: a warm orange on the
  /// black island and a dark Lock Screen, a deep one on a light Lock Screen
  static let flame = Color(red: 0xF2 / 255, green: 0x8A / 255, blue: 0x1B / 255)
  static let flameHeart = Color(red: 1, green: 0xD8 / 255, blue: 0x4A / 255)
  static let fire = Color(red: 1, green: 0xB0 / 255, blue: 0x4A / 255)
  static let fireInk = Color(red: 0xB8 / 255, green: 0x56 / 255, blue: 0)

  /// The flame is lit: it was at the last update, or the phone is redrawing at the moment it lights. Never once the
  /// fast has ended, and never where the app sent no flame (`lit` is nil then). Past the goal it stays lit until the
  /// fast ends (Tengbo, 2026-12-13: "就算达到目标了之后 也继续把火焰持续放在上面 直到结束"; before 0.250.0 it went out at the goal).
  static func lit(_ s: LightlyFastAttributes.ContentState, stale: Bool) -> Bool {
    guard let lit = s.lit, s.ended == nil else { return false }
    return lit || (stale && (s.next ?? 0) & 1 != 0)
  }

  /// The app's own language for the phone's time words ("in 3 hours", "3小时后"), whatever the phone is set to.
  static func locale(_ lang: String) -> Locale { Locale(identifier: lang == "zh" ? "zh-Hans" : "en") }

  /// The app's own link (its id is this extension's id without ".LightlyLive"): Today, where End fast is a hold.
  static var todayURL: URL { link("today") }

  /// Friends, for the group's widget (0.263.0).
  static var friendsURL: URL { link("friends") }

  /// 轻伴 (the China edition) is built with its own app id, app.bluemoon.fasting.cn (as WidgetState.china says for the
  /// widgets).
  static var china: Bool { (Bundle.main.bundleIdentifier ?? "").contains(".fasting.cn") }

  /// "Your body now" (0.247.0): the stage words open the sheet over Today while a fast runs; with no fast, or in Care
  /// mode, the app opens Today alone (lib/native/live.dart, openBody).
  static var bodyURL: URL { link("body") }

  /// Where the flame lights along the line, 0 to 1; nil where the app sent no flame or it lies outside the fast.
  static func flameAt(_ a: LightlyFastAttributes) -> Double? {
    guard let f = a.flame, a.goal > a.start else { return nil }
    let x = f.timeIntervalSince(a.start) / a.goal.timeIntervalSince(a.start)
    return x > 0 && x < 1 ? x : nil
  }

  /// The clock time the flame lights, for the title before it has ("Fat burning from 09:14"); nil once it is lit, past
  /// the goal, or where there is no flame.
  static func flameFrom(_ a: LightlyFastAttributes, lit: Bool, done: Bool) -> String? {
    guard !lit, !done, let f = a.flame, f < a.goal else { return nil }
    return hm(f)
  }

  /// Start in the eating window (0.212.0): the app opens with the fast running, or with Today's "Start from 20:00" choice
  /// when the tap comes more than 15 minutes after the planned time (lib/native/live.dart, startFromLink).
  static var startURL: URL { link("start") }

  private static func link(_ host: String) -> URL {
    let id = (Bundle.main.bundleIdentifier ?? "app.bluemoon.fasting.LightlyLive").replacingOccurrences(of: ".LightlyLive", with: "")
    return URL(string: "\(id)://\(host)")!
  }

  /// The big number: time left until the goal (counting itself down), then time fasted (counting up), as on Today.
  @ViewBuilder static func big(_ a: LightlyFastAttributes, done: Bool) -> some View {
    if done || a.goal <= a.start {
      Text(a.start, style: .timer)
    } else {
      Text(timerInterval: a.start...a.goal, countsDown: true)
    }
  }

  /// "Goal in 3 hours" / "目标 3小时后", counting by itself; the time left takes `accent` once the goal is near. On iOS
  /// 18 the phone words it ("in 9 hours", "in 45 minutes", and "5 minutes ago" if the goal passes before the app can
  /// say "Goal reached"); older iPhones say "5 hr, 12 min" while the goal is far and count down in digits when it is
  /// near. The word always comes first: the phone keeps room for the longest wording the time could take, so a word
  /// after it stood apart behind a gap ("3小时后      达成目标", Tengbo, 2026-12-04, 0.151.0).
  @ViewBuilder static func goalIn(_ a: LightlyFastAttributes, t: Words, accent: Color?) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 0) {
      if #available(iOS 18.0, *) {
        Text(t.goalWord)
        if let accent {
          Text(.currentDate, format: .reference(to: a.goal)).foregroundStyle(accent)
        } else {
          Text(.currentDate, format: .reference(to: a.goal))
        }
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

/// The app's words in English and Chinese (the same strings as lib/, L(en, zh)). A Ramadan fast (0.196.0) runs from Fajr
/// to Iftar: its ends, its headline and its title say so, and its button only opens the app (sunset ends the fast).
struct Words {
  let zh: Bool
  let ram: Bool
  init(_ lang: String, ram: Bool = false) {
    zh = lang == "zh"
    self.ram = ram
  }
  private func l(_ en: String, _ zh: String) -> String { self.zh ? zh : en }
  var reached: String { ram ? l("Iftar time", "开斋时间到") : l("Goal reached", "目标达成") }
  /// The goal's clock time is said as a time of day, never "Goal 13:35", which reads like a timer of 13 minutes 35
  /// seconds (Tengbo, 2026-12-12, picked "Ends at 13:35" without a clock icon). Under or before a time on its own:
  var ends: String { ram ? l("Iftar", "开斋") : l("Ends", "结束") }
  /// in a line: "Ends at 13:35" / "结束于 13:35"
  var endsAt: String { ram ? l("Iftar at", "开斋") : l("Ends at", "结束于") }
  /// once the goal has passed and the fast still runs: "Reached 13:35" / "达成 13:35"
  var hit: String { ram ? l("Iftar", "开斋") : l("Reached", "达成") }
  var end: String { ram ? l("Open", "打开") : l("End fast", "结束断食") }
  var fasted: String { l("Fasted", "已断食") }
  var fasting: String { ram ? l("Ramadan", "斋月") : l("Fasting", "断食中") }
  /// from 12 hours, beside the flame: the app's own stage words (0.247.0; until then the short "Fat burning" / 燃脂中)
  var burning: String { l("Fat burning speeds up", "脂肪燃烧加快") }
  /// the same on the opened island, where the whole line does not fit beside the camera (0.256.1)
  var burnShort: String { l("Fat burning", "燃脂中") }
  /// before 12 hours, the clock time the flame lights: "Fat burning from 09:14" / "09:14 起，脂肪燃烧加快"
  func burnFrom(_ hm: String) -> String { l("Fat burning from \(hm)", "\(hm) 起，脂肪燃烧加快") }
  var started: String { ram ? l("Fajr", "晨礼") : l("Started", "开始") }
  var ended: String { l("Ended", "结束") }
  /// before the phone's "in 3 hours" / "3小时后"
  var goalWord: String { ram ? l("Iftar ", "开斋 ") : l("Goal ", "目标 ") }
  var goalInDigits: String { ram ? l("Iftar in ", "距开斋 ") : l("Goal in ", "距目标 ") }
  /// StandBy's words over the big number, as Today's (lib/screens/today.dart)
  var timeLeft: String { ram ? l("Iftar in", "离开斋还有") : l("Time left", "剩余时间") }
  // the eating window (0.212.0): short words for small places, as Tengbo asks for outside the app
  var eatingWindow: String { l("Eating window", "进食时间") }
  var nextFast: String { l("Next fast", "下次断食") }
  var timeToFast: String { l("Time to fast", "该开始断食了") }
  var start: String { l("Start", "开始") }
  func lastFast(_ h: Double) -> String { l("Last fast \(hours(h))", "上次断食 \(hours(h))") }
  func planned(_ hm: String) -> String { l("Planned \(hm)", "计划 \(hm)") }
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

// MARK: - StandBy

/// The Lock Screen card, or the whole screen in StandBy, an iPhone charging on its side (Tengbo picked "A · StandBy, full
/// screen" from pictures, 2026-12-11, after asking for the Moon as the phone's screensaver: iPhone lets no app set the
/// wallpaper or take the Lock Screen over as a music player's cover does, and StandBy is the one place a fast can fill
/// the screen). iPhones before iOS 17 have no StandBy.
struct LockOrStand: View {
  let a: LightlyFastAttributes
  let s: LightlyFastAttributes.ContentState
  let stale: Bool

  var body: some View {
    if a.win == true {
      WindowLock(a: a, s: s, stale: stale)
    } else if #available(iOS 17.0, *) {
      StandAware(a: a, s: s, stale: stale)
    } else {
      LockView(a: a, s: s, stale: stale)
    }
  }
}

@available(iOS 17.0, *)
struct StandAware: View {
  let a: LightlyFastAttributes
  let s: LightlyFastAttributes.ContentState
  let stale: Bool
  @Environment(\.isActivityFullscreen) private var full

  var body: some View {
    if full {
      // black to the screen's edges, like Apple's own StandBy screens: iPhone spreads the card's colour over the whole
      // screen (0.205.0 painted a blue of its own inside the card, which stayed a band across the middle)
      StandView(a: a, s: s, stale: stale)
        .activityBackgroundTint(Color.black)
    } else {
      LockView(a: a, s: s, stale: stale)
    }
  }
}

/// StandBy (Tengbo picked "The Moon leads" from pictures, 2026-12-11, after 0.205.0's first try showed a grey box in a
/// thin band): on black, the real Moon as large as the card allows, lit as far as the fast has come, and beside it the
/// time left in the phone's own type, large enough for across the room. By day the Sun, whole. Nothing else: no route,
/// signs or button. StandBy shows the Lock Screen card at twice its size, so every size here is half of what is seen.
/// The card takes its full height, 160 points (a view that asks for none is given a strip), and its pictures are small
/// enough for iPhone to draw (tool/standby/render_discs.py). StandBy's night mode turns it red in the dark by itself.
struct StandView: View {
  let a: LightlyFastAttributes
  let s: LightlyFastAttributes.ContentState
  let stale: Bool

  /// the ball's width on the card, the size its pictures are made for
  static let ball: CGFloat = 142

  var body: some View {
    let t = Words(a.lang, ram: a.ram ?? false)
    let done = Phase(s, stale: stale) == .done
    let quiet = Live.cream.opacity(0.62)
    HStack(spacing: 24) {
      StandOrb(a: a, s: s, done: done)
        .frame(width: StandView.ball, height: StandView.ball)
      VStack(alignment: .leading, spacing: 2) {
        Group {
          if s.ended != nil {
            Text(t.ended).foregroundStyle(quiet)
          } else if done {
            Text(t.reached).foregroundStyle(Live.green)
          } else {
            Text(t.timeLeft).foregroundStyle(quiet)
          }
        }
        .font(.system(size: 12, weight: .semibold))
        .lineLimit(1)
        Group {
          if let e = s.ended {
            Text(t.duration(e.timeIntervalSince(a.start)))
          } else {
            Live.big(a, done: done)
          }
        }
        .font(.system(size: 42, weight: .medium))
        .monospacedDigit()
        .foregroundStyle(Live.cream)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        Text("\(done ? t.hit : t.endsAt) \(Live.hm(a.goal))")
          .font(.system(size: 12, weight: .semibold))
          .monospacedDigit()
          .foregroundStyle(quiet)
          .lineLimit(1)
      }
      // a time that counts by itself asks for all the width there is and would push the Moon to the edge: a column of
      // its own width keeps the two together in the middle
      .frame(width: 170, alignment: .leading)
    }
    .frame(maxWidth: .infinity)
    .frame(height: 160)
  }
}

/// StandBy's Moon or Sun. The Moon is lit from the right as far as the fast has come, and its shadow moves by itself
/// (MoonShadow); once the goal is reached it is whole, with a pale ring of light. The Sun has no phase.
struct StandOrb: View {
  let a: LightlyFastAttributes
  let s: LightlyFastAttributes.ContentState
  let done: Bool

  var body: some View {
    let whole = (done && s.ended == nil) || a.goal <= a.start
    ZStack {
      if s.sun {
        StandGlow(color: Color(red: 1, green: 0.55, blue: 0.13), strength: 0.5)
        StandBall(name: "StandSun")
      } else {
        if whole { StandGlow(color: Color(red: 0.86, green: 0.9, blue: 1), strength: 0.34) }
        StandBall(name: "StandMoon")
        if !whole { MoonShadow(a: a, fixed: s.ended == nil ? nil : s.progress) }
      }
    }
  }
}

/// One whole picture of the ball and, over it, the same ball as four quarters at twice the sharpness, since StandBy
/// shows everything at twice its size and iPhone refuses any one picture larger than the card. Should a hairline ever
/// open between the quarters, the whole picture under them shows through, in the same colours.
struct StandBall: View {
  let name: String

  var body: some View {
    ZStack {
      part("")
      VStack(spacing: 0) {
        HStack(spacing: 0) { part("1"); part("2") }
        HStack(spacing: 0) { part("3"); part("4") }
      }
    }
    .clipShape(Circle())
  }

  private func part(_ n: String) -> some View {
    Image(name + n).resizable().interpolation(.high)
  }
}

/// The part of the Moon the light has not reached. iPhone redraws a Live Activity only now and then, and the only
/// things that move between are its own clocks and progress bars, so the shadow is made of those: one thin bar across
/// each strip of the ball, as wide as the ball is there, emptying from the right as the fast goes on. Side by side their
/// ends draw the curved edge of a real phase, and it reaches the left rim at the goal. Multiplied onto the picture, the
/// shadow keeps the Moon's seas faintly showing in night blue, as in the close-up. [fixed] is for a fast that has
/// ended: the shadow stays where the fast left it.
///
/// The strips are made one picture (compositingGroup) before they are softened and multiplied. Without that iPhone
/// softens and multiplies each strip by itself: every strip fades toward its neighbours, the shadow comes out a third as
/// bright as the lit side instead of a tenth, grey, and striped (the simulator's pictures of run 48800352330). Each
/// strip also reaches [over] points past the ball on both sides, and one strip past it above and below, so the
/// softened edge of the picture falls outside the ball and no pale line is left along the dark rim; the same reach
/// takes the shadow wholly off the ball at the goal.
struct MoonShadow: View {
  let a: LightlyFastAttributes
  let fixed: Double?
  private let row: CGFloat = 4
  private let over: CGFloat = 4

  var body: some View {
    GeometryReader { g in
      let d = min(g.size.width, g.size.height)
      let n = Int((d / row).rounded(.up)) + 2
      let top = (d - CGFloat(n) * row) / 2
      VStack(spacing: 0) {
        ForEach(0..<n, id: \.self) { i in
          // where this strip's middle is on the ball, -1 at the top and 1 at the bottom; the strips beyond the ball
          // are as wide as the nearest one on it
          let y = min(max((top + (CGFloat(i) + 0.5) * row) / d * 2 - 1, -1 + row / d), 1 - row / d)
          bar
            .progressViewStyle(.linear)
            .tint(Live.moonDark)
            .scaleEffect(x: 1, y: 4, anchor: .center)
            .frame(width: d * max(1 - y * y, 0).squareRoot() + 2 * over, height: row)
            .clipped()
        }
      }
      .frame(width: g.size.width, height: g.size.height)
    }
    .compositingGroup()
    .blur(radius: 2)
    .clipShape(Circle())
    .compositingGroup()
    .blendMode(.multiply)
  }

  @ViewBuilder private var bar: some View {
    if let fixed {
      ProgressView(value: 1 - min(max(fixed, 0), 1))
    } else {
      ProgressView(timerInterval: a.start...a.goal, countsDown: true, label: { EmptyView() }, currentValueLabel: { EmptyView() })
    }
  }
}

/// A soft ring of light just outside the ball: the Sun's glow, and the full Moon's once the goal is reached. It ends
/// inside the card's height.
struct StandGlow: View {
  let color: Color
  let strength: Double

  var body: some View {
    GeometryReader { g in
      let r = min(g.size.width, g.size.height) / 2
      RadialGradient(colors: [color.opacity(strength), color.opacity(0)], center: .center, startRadius: r * 0.97, endRadius: r * 1.12)
        .frame(width: r * 2.3, height: r * 2.3)
        .position(x: g.size.width / 2, y: g.size.height / 2)
    }
  }
}

// MARK: - The eating window

/// The eating window outside the app (0.212.0; Tengbo, 2026-12-11: testers "forgot to go back to the app and to start
/// fasting", and he picked "A · Moon rests" from pictures). As on Today in the eating window: the moon (or sun) as full as
/// the last fast made it, resting, and when the next fast starts as a clock time, never a countdown, with a quiet Start.
/// At the planned time the phone redraws it by itself (the content goes stale then) as "Time to fast" with a yellow
/// Start. No line, nothing that runs down, no alert or sound. Start opens the app with the fast running.
enum WindowLook {
  /// the planned time has come
  static func due(_ s: LightlyFastAttributes.ContentState, stale: Bool) -> Bool { s.reached || stale }
}

/// The Lock Screen card (and StandBy, and the banner on iPhones without the island).
struct WindowLock: View {
  let a: LightlyFastAttributes
  let s: LightlyFastAttributes.ContentState
  let stale: Bool
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let t = Words(a.lang)
    let due = WindowLook.due(s, stale: stale)
    let dark = scheme == .dark
    let unlit = dark ? Live.unlitIsland : Color(red: 0xE3 / 255, green: 0xDE / 255, blue: 0xD2 / 255)
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 7) {
        Disc(p: s.progress, sun: s.sun, unlit: unlit)
          .frame(width: 18, height: 18)
        Text(due ? t.planned(Live.hm(a.goal)) : t.eatingWindow)
          .font(.system(size: 13, weight: .medium))
          .foregroundStyle(.secondary)
          .lineLimit(1)
        Spacer(minLength: 8)
        if let h = a.lastH {
          Text(t.lastFast(h))
            .font(.system(size: 13, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
      }
      HStack(spacing: 10) {
        WindowHeadline(a: a, t: t, due: due, quiet: Color.secondary)
          .font(.system(size: 22, weight: .semibold))
          .lineLimit(1)
          .minimumScaleFactor(0.7)
        Spacer(minLength: 0)
        WindowStart(t: t, due: due, quiet: Color.primary.opacity(0.12), ink: Color.primary, height: 36)
      }
      .padding(.top, 6)
    }
    .padding(14)
  }
}

/// "Next fast 20:00" (the words quiet, the time bright), then "Time to fast".
struct WindowHeadline: View {
  let a: LightlyFastAttributes
  let t: Words
  let due: Bool
  let quiet: Color

  var body: some View {
    if due {
      Text(t.timeToFast)
    } else {
      (Text(t.nextFast + " ").foregroundColor(quiet) + Text(Live.hm(a.goal))).monospacedDigit()
    }
  }
}

/// Start: quiet glass while the window lasts (starting early is fine), the sun's yellow from the planned time on.
struct WindowStart: View {
  let t: Words
  let due: Bool
  let quiet: Color
  let ink: Color
  let height: CGFloat

  var body: some View {
    Link(destination: Live.startURL) {
      Text(t.start)
        .font(.system(size: 15, weight: .semibold))
        .foregroundStyle(due ? Color.black : ink)
        .lineLimit(1)
        .padding(.horizontal, 18)
        .frame(height: height)
        .background(Capsule().fill(due ? Live.sunYellow : quiet))
    }
  }
}

enum WindowIsland {
  static func island(a: LightlyFastAttributes, s: LightlyFastAttributes.ContentState, stale: Bool) -> DynamicIsland {
    let t = Words(a.lang)
    let due = WindowLook.due(s, stale: stale)
    return DynamicIsland {
      DynamicIslandExpandedRegion(.leading) {
        HStack(spacing: 7) {
          Disc(p: s.progress, sun: s.sun, unlit: Live.unlitIsland)
            .frame(width: 20, height: 20)
          Text(due ? t.planned(Live.hm(a.goal)) : t.eatingWindow)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Live.dim)
            .lineLimit(1)
        }
        .padding(.leading, 6)
      }
      DynamicIslandExpandedRegion(.trailing) {
        if let h = a.lastH {
          Text(t.lastFast(h))
            .font(.system(size: 13, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(Live.dim)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.trailing, 6)
        }
      }
      DynamicIslandExpandedRegion(.bottom) {
        // 38 pt like End fast: the opened island cuts off what does not fit (see the fast's island above)
        HStack(spacing: 12) {
          WindowHeadline(a: a, t: t, due: due, quiet: Live.dim)
            .font(.system(size: 19, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
          Spacer(minLength: 0)
          WindowStart(t: t, due: due, quiet: Color.white.opacity(0.15), ink: .white, height: 38)
        }
        .padding(.horizontal, 6)
        .environment(\.locale, Live.locale(a.lang))
      }
    } compactLeading: {
      Disc(p: s.progress, sun: s.sun, unlit: Live.unlitIsland)
        .frame(width: 22, height: 22)
    } compactTrailing: {
      // the next fast's clock time, still; from the planned time "Start" in yellow
      Text(due ? t.start : Live.hm(a.goal))
        .font(.system(size: 15, weight: .semibold))
        .monospacedDigit()
        .lineLimit(1)
        .foregroundStyle(due ? Live.sunYellow : Live.cream)
    } minimal: {
      Disc(p: s.progress, sun: s.sun, unlit: Live.unlitIsland)
        .frame(width: 22, height: 22)
    }
    .widgetURL(Live.todayURL)
    .keylineTint(Live.cream)
  }
}
