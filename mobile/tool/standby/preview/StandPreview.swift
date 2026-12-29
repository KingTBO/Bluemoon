// A stand-in for StandBy, for pictures (tool/standby/preview.sh): an iPhone simulator cannot be put into StandBy, and
// a branch reaches TestFlight only once merged, so this small app draws the Live Activity's own StandView
// (ios/LightlyLive/LightlyLiveViews.swift, the very file the app ships) the way StandBy shows it: on black, the Lock
// Screen card at twice its size, the phone on its side. It is built by hand on the Mac and never ships.
// What it cannot show is what only iPhone's real StandBy does: its red night mode, and how it treats the card's edges.
import ActivityKit
import SwiftUI

@main
struct StandPreviewApp: App {
  var body: some Scene {
    WindowGroup {
      Stand()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .preferredColorScheme(.dark)
    }
  }
}

struct Stand: View {
  var body: some View {
    let look = ProcessInfo.processInfo.environment["STAND_LOOK"] ?? "moon"
    if look == "lab" {
      Lab()
    } else if look.hasPrefix("win") {
      window(look)
    } else if look == "island" {
      island()
    } else if look.hasPrefix("lock") {
      lock(look)
    } else {
      stand(look)
    }
  }

  private func stand(_ look: String) -> some View {
    let (a, s) = Stand.fast(look)
    return GeometryReader { g in
      let long = max(g.size.width, g.size.height), short = min(g.size.width, g.size.height)
      ZStack {
        Color.black
        // the Lock Screen card is as wide as the phone held upright, less 8 points each side
        StandView(a: a, s: s, stale: false)
          .frame(width: short - 16, height: 160)
          .scaleEffect(2)
      }
      .frame(width: long, height: short)
      // the simulator stands upright: the screen is drawn turned, and preview.sh turns the picture back
      .rotationEffect(.degrees(g.size.height > g.size.width ? 90 : 0))
      .position(x: g.size.width / 2, y: g.size.height / 2)
    }
    .ignoresSafeArea()
  }

  /// The eating window's Lock Screen card (WindowLock, 0.212.0), at twice its size on a Lock Screen's colours, the same
  /// way round as StandBy's pictures. win: 3 hours into an 8 hour window after a full 16 hour fast; windue: the planned
  /// time has come ("Time to fast"); winzh: the same in 中文; winlight: the window on a light Lock Screen; winearly: after
  /// a fast that ended at 10 hours.
  private func window(_ look: String) -> some View {
    let now = Date(), h = 3600.0
    let due = look == "windue" || look == "winzh"
    let start = now.addingTimeInterval(due ? -8.4 * h : -3 * h)
    let early = look == "winearly"
    let a = LightlyFastAttributes(start: start, goal: start.addingTimeInterval(8 * h), goalH: 8, lang: look == "winzh" ? "zh" : "en",
                                  win: true, lastH: early ? 10 : 16)
    let s = LightlyFastAttributes.ContentState(progress: early ? 10.0 / 16 : 1, sun: false, reached: due)
    let light = look == "winlight"
    return GeometryReader { g in
      let long = max(g.size.width, g.size.height), short = min(g.size.width, g.size.height)
      ZStack {
        LinearGradient(colors: light ? [Color(white: 0.92), Color(white: 0.8)] : [Color(red: 0.16, green: 0.15, blue: 0.31), Color(red: 0.03, green: 0.04, blue: 0.1)],
                       startPoint: .top, endPoint: .bottom)
        WindowLock(a: a, s: s, stale: false)
          .frame(width: short - 16)
          .background(RoundedRectangle(cornerRadius: 22).fill(light ? Color.white.opacity(0.55) : Color.white.opacity(0.08)))
          .environment(\.colorScheme, light ? .light : .dark)
          .scaleEffect(2)
      }
      .frame(width: long, height: short)
      .rotationEffect(.degrees(g.size.height > g.size.width ? 90 : 0))
      .position(x: g.size.width / 2, y: g.size.height / 2)
    }
    .ignoresSafeArea()
  }

  /// A 16 hour fast `into` hours along, with the flame lit from 12 hours, as the app sends it (lib/native/live.dart).
  static func at(_ into: Double, zh: Bool = false) -> (LightlyFastAttributes, LightlyFastAttributes.ContentState) {
    let now = Date(), h = 3600.0, goalH = 16.0
    let a = LightlyFastAttributes(start: now.addingTimeInterval(-into * h), goal: now.addingTimeInterval((goalH - into) * h),
                                  goalH: goalH, lang: zh ? "zh" : "en", flame: now.addingTimeInterval((12 - into) * h))
    let s = LightlyFastAttributes.ContentState(progress: min(into / goalH, 1), sun: false, reached: into >= goalH,
                                               near: into >= goalH - 4, lit: into >= 12, next: 4, marks: [4 / goalH, 8 / goalH, 12 / goalH],
                                               hour: into >= goalH - 1 && into < goalH)
    return (a, s)
  }

  /// The small Dynamic Island (0.230.0: "Ends 13:35" on the right, the flame inside the ring from 12 hours), drawn as
  /// iPhone lays it out: the ring, the camera's black in the middle, the right side; at twice its size, one row per
  /// moment: 8 hours into 16, 13 hours (flame), the same in 中文, the last 4 hours, the last hour, past the goal (the flame still
  /// lit, 0.250.0), the same in 中文; then 轻伴's time left (0.338.0), far and near.
  private func island() -> some View {
    let rows: [(Double, Bool, String)] = [(8, false, "8 h"), (13, false, "13 h"), (13, true, "13 h 中文"), (14.6, false, "14.6 h"),
                                          (15.4, false, "15.4 h"), (16.4, false, "16.4 h"), (16.4, true, "16.4 h 中文"),
                                          (8, true, "8 h 轻伴"), (14.6, true, "14.6 h 轻伴")]
    RingDisc.still = true
    return GeometryReader { g in
      let long = max(g.size.width, g.size.height), short = min(g.size.width, g.size.height)
      ZStack {
        LinearGradient(colors: [Color(red: 0.17, green: 0.21, blue: 0.31), Color(red: 0.1, green: 0.13, blue: 0.2)], startPoint: .top, endPoint: .bottom)
        VStack(alignment: .leading, spacing: 6) {
          ForEach(rows.indices, id: \.self) { i in
            let (into, zh, name) = rows[i]
            let (a, s) = Stand.at(into, zh: zh)
            let ph = Phase(s, stale: false)
            HStack(spacing: 14) {
              HStack(spacing: 0) {
                RingDisc(a: a, s: s, phase: ph, lit: Live.lit(s, stale: false))
                Spacer(minLength: 126)
                CompactEnd(a: a, s: s, phase: ph, t: Words(a.lang), cn: name.hasSuffix("轻伴"))
              }
              .padding(.leading, 5).padding(.trailing, 10)
              .frame(height: 37)
              .background(Capsule().fill(.black))
              .fixedSize()
              Text(name).font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.6))
            }
          }
        }
        .scaleEffect(1.5)
      }
      .frame(width: long, height: short)
      .rotationEffect(.degrees(g.size.height > g.size.width ? 90 : 0))
      .position(x: g.size.width / 2, y: g.size.height / 2)
    }
    .ignoresSafeArea()
  }

  /// The Lock Screen card (LockView) at twice its size on a Lock Screen's colours: lock 9 hours into 16, lockflame 13
  /// hours (the flame and "Fat burning"), lockzh the same in 中文, lockgoal past the goal.
  private func lock(_ look: String) -> some View {
    let into: Double = look == "lock" ? 9 : look == "lockgoal" ? 16.4 : 13
    let (a, s) = Stand.at(into, zh: look == "lockzh")
    return GeometryReader { g in
      let long = max(g.size.width, g.size.height), short = min(g.size.width, g.size.height)
      ZStack {
        LinearGradient(colors: [Color(red: 0.16, green: 0.15, blue: 0.31), Color(red: 0.03, green: 0.04, blue: 0.1)], startPoint: .top, endPoint: .bottom)
        LockView(a: a, s: s, stale: false)
          .frame(width: short - 16)
          .background(RoundedRectangle(cornerRadius: 22).fill(Color.white.opacity(0.08)))
          .environment(\.colorScheme, .dark)
          .scaleEffect(2)
      }
      .frame(width: long, height: short)
      .rotationEffect(.degrees(g.size.height > g.size.width ? 90 : 0))
      .position(x: g.size.width / 2, y: g.size.height / 2)
    }
    .ignoresSafeArea()
  }

  /// A 16 hour fast as far along as [look] says, ending or counting from this very moment.
  static func fast(_ look: String) -> (LightlyFastAttributes, LightlyFastAttributes.ContentState) {
    let now = Date(), h = 3600.0, goalH = 16.0
    var into = 9 * h, sun = false, reached = false, lang = "en"
    var ended: Date?
    switch look {
    case "crescent": into = 1.8 * h
    case "nearly": into = 14.6 * h
    case "goal":
      into = 16.4 * h
      reached = true
    case "sun":
      into = 6 * h
      sun = true
    case "ended":
      into = 12 * h
      ended = now
    case "zh": lang = "zh"
    default: break
    }
    let a = LightlyFastAttributes(start: now.addingTimeInterval(-into), goal: now.addingTimeInterval(goalH * h - into), goalH: goalH, lang: lang)
    let s = LightlyFastAttributes.ContentState(progress: min(into / (goalH * h), 1), sun: sun, reached: reached, ended: ended)
    return (a, s)
  }
}

/// What iPhone's own progress bar really is, on white: the shadow on the Moon is made of these (MoonShadow), so its
/// height, its colours and what scaling does to it decide how dark and how even the shadow comes out. Yellow is each
/// sample's own frame. From the top: a plain bar; one stretched to four times its height; three rows as MoonShadow
/// stacks them; a bar on a timer; a timer bar in the shadow's own colour. Then, on grey, the same three rows softened
/// and multiplied the two ways: each row by itself (pale and striped, what MoonShadow first did), and as one picture
/// (compositingGroup, what it does now: an even night blue).
struct Lab: View {
  private var strips: some View {
    VStack(spacing: 0) {
      ForEach(0..<3, id: \.self) { _ in
        ProgressView(value: 0.5).progressViewStyle(.linear).tint(Live.moonDark)
          .scaleEffect(x: 1, y: 4, anchor: .center)
          .frame(width: 60, height: 4)
          .clipped()
      }
    }
  }

  var body: some View {
    let now = Date(), span = now.addingTimeInterval(-3600)...now.addingTimeInterval(3600)
    ZStack {
      Color.white
      VStack(alignment: .leading, spacing: 12) {
        ProgressView(value: 0.5).tint(.black).frame(width: 60).background(Color.yellow)
        ProgressView(value: 0.5).tint(.black).scaleEffect(x: 1, y: 4, anchor: .center).frame(width: 60).background(Color.yellow)
        VStack(spacing: 0) {
          ForEach(0..<3, id: \.self) { _ in
            ProgressView(value: 0.5).progressViewStyle(.linear).tint(.black)
              .scaleEffect(x: 1, y: 4, anchor: .center)
              .frame(width: 60, height: 4)
              .clipped()
          }
        }
        .background(Color.yellow)
        ProgressView(timerInterval: span, countsDown: true, label: { EmptyView() }, currentValueLabel: { EmptyView() })
          .tint(.black).frame(width: 60).background(Color.yellow)
        ProgressView(timerInterval: span, countsDown: true, label: { EmptyView() }, currentValueLabel: { EmptyView() })
          .tint(Live.moonDark).frame(width: 60).background(Color.yellow)
        strips.blur(radius: 2).blendMode(.multiply)
          .frame(width: 60, height: 12).background(Color(white: 0.6))
        strips.compositingGroup().blur(radius: 2).compositingGroup().blendMode(.multiply)
          .frame(width: 60, height: 12).background(Color(white: 0.6))
      }
    }
    .ignoresSafeArea()
  }
}
