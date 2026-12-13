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
    /// "Your body now" outside the app (Tengbo, 2026-12-03). The flame was lit at this update: 12 hours in, when fat
    /// burning speeds up. Nil where there is no flame: a plan of 12 hours or less, Care mode, a Ramadan fast.
    var lit: Bool?
    /// What the one moment the phone redraws by itself (when this content goes stale) stands for, added up: 1 the flame
    /// lights, 2 the last 4 hours begin, 4 the goal is reached, 8 the last hour begins (since 0.153.0). Nil in content from before 0.141.0, which went stale
    /// when the last 4 hours began or at the goal.
    var next: Int?
    /// 0.141.0 to 0.246.x: where the three stage signs sat on the line. Since 0.247.0 the app sends none (the title says
    /// the stage; `flame` in the attributes marks the line); kept so older content still decodes.
    var marks: [Double]?
    /// the last hour before the goal had begun at this update: the small island counts down in minutes and seconds.
    /// Nil in content from before 0.153.0.
    var hour: Bool?
  }

  var start: Date
  var goal: Date
  var goalH: Double
  /// "en" or "zh", the app's language
  var lang: String
  /// a Ramadan fast (0.196.0): Fajr to Iftar in the words, and no End fast. Nil in a Live Activity from an older build.
  var ram: Bool?
  /// The eating window, not a fast (0.212.0, Tengbo picked "A · Moon rests", 2026-12-11): `start` is when the last fast
  /// ended, `goal` when the next fast is planned to start, `goalH` the window's hours. "Next fast 20:00" with a quiet
  /// Start until `goal`, then "Time to fast" with a yellow Start (the content goes stale there, or is `reached`).
  /// `progress` is how full the last fast made the moon; it rests and never drains. Nil: a fast.
  var win: Bool?
  /// the eating window's last fast, in hours ("Last fast 16 h")
  var lastH: Double?
  /// when the flame of "Your body now" lights, 12 hours in (0.247.0): the title says "Fat burning from 09:14" until
  /// then, and a point marks it on the line. Nil on a plan of 12 hours or less, in Care mode, for a Ramadan fast, and in
  /// a Live Activity from an older build.
  var flame: Date?
}
