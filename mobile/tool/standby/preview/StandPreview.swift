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
