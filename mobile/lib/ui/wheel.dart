import 'package:flutter/cupertino.dart';

/// A [CupertinoPicker] that keeps one scroll controller for its whole life.
///
/// Every pick redraws the screen around the wheel. A wheel that is handed a new controller on each redraw starts
/// over from a fresh scroll position in the middle of its glide, and the snap that should centre the choice is
/// lost: the wheel stops between two rows (Tengbo's recording, 27 Nov 2026). This wheel owns its controller, so a
/// redraw never touches a moving wheel. When [index] changes from outside while the wheel is still, it jumps there.
class KeptPicker extends StatefulWidget {
  final int index;
  final double itemExtent;
  final bool looping;
  final ValueChanged<int> onSelectedItemChanged;
  final List<Widget> children;
  const KeptPicker({
    super.key,
    required this.index,
    required this.itemExtent,
    required this.onSelectedItemChanged,
    required this.children,
    this.looping = false,
  });
  @override
  State<KeptPicker> createState() => KeptPickerState();
}

class KeptPickerState extends State<KeptPicker> {
  late final FixedExtentScrollController controller = FixedExtentScrollController(initialItem: _clamp(widget.index));

  int _clamp(int i) => widget.children.isEmpty ? 0 : (widget.looping ? i % widget.children.length : i.clamp(0, widget.children.length - 1));

  @override
  void didUpdateWidget(KeptPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!controller.hasClients || widget.children.isEmpty) return;
    final n = widget.children.length, want = _clamp(widget.index);
    final shown = widget.looping ? controller.selectedItem % n : controller.selectedItem;
    final moving = controller.position.isScrollingNotifier.value;
    if (shown != want && !moving) {
      final at = widget.looping ? controller.selectedItem - shown + want : want;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && controller.hasClients && !controller.position.isScrollingNotifier.value) controller.jumpToItem(at);
      });
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CupertinoPicker(
        itemExtent: widget.itemExtent,
        looping: widget.looping,
        scrollController: controller,
        onSelectedItemChanged: widget.onSelectedItemChanged,
        children: widget.children,
      );
}
