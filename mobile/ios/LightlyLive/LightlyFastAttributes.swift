import ActivityKit
import Foundation

/// What a running fast's Live Activity knows. The app has an identical copy in Runner/LiveFast.swift: ActivityKit matches the
/// two by name and shape, so change both together.
/// Only the start, the goal and the language: never a plan name, weight, streak or friends.
struct LightlyFastAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    /// how far the fast had come at the last update, 0 to 1: the wedge of the disc (Tengbo's pick 1B: it moves when
    /// the app or iPhone's background refresh updates it; the time itself always counts on its own)
    var progress: Double
    /// sun between the local sunrise and sunset, moon the rest of the day
    var sun: Bool
    /// the goal has passed (the view also switches by itself at the goal: the Live Activity goes stale then)
    var reached: Bool
    /// the fast was ended and kept: the Lock Screen shows its total for 15 minutes
    var ended: Date?
    /// the last 4 hours before the goal had begun at this update: the words count down from then on. Until then the
    /// content goes stale when they begin, afterwards at the goal (see Phase). Optional, as content from an older build has none.
    var near: Bool?
    /// the sun (not the moon) will be up at the goal: the disc waiting at the end of the line
    var goalSun: Bool?
  }

  var start: Date
  var goal: Date
  var goalH: Double
  /// "en" or "zh", the app's language
  var lang: String
}
