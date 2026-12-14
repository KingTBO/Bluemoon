import SwiftUI
import WidgetKit

/// The widget extension: the Live Activity of a running fast (Dynamic Island, Lock Screen, StandBy) and the Home Screen and
/// Lock Screen widgets (HomeWidgets.swift, docs/widgets.md; 轻伴 only until Bluemoon's own views are built).
@main
struct LightlyLiveBundle: WidgetBundle {
  var body: some Widget {
    LightlyLiveActivity()
    HomeWidget()
    GroupWidget()
  }
}
