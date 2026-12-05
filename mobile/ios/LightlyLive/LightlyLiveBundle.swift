import SwiftUI
import WidgetKit

/// The Lightly widget extension. For now it holds only the Live Activity of a running fast (Dynamic Island and Lock Screen);
/// the home-screen widgets (docs/widgets.md) will join it here.
@main
struct LightlyLiveBundle: WidgetBundle {
  var body: some Widget {
    LightlyLiveActivity()
  }
}
