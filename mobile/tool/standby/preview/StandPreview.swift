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
    let (a, s) = Stand.fast(ProcessInfo.processInfo.environment["STAND_LOOK"] ?? "moon")
    GeometryReader { g in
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
