import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A compact live-room composer. The home-indicator inset stays outside the
/// surface, and a wide chat pane does not stretch its controls across the screen.
class LiveDanmakuBar extends StatelessWidget {
  const LiveDanmakuBar({
    super.key,
    required this.bottomInset,
    required this.builder,
    this.indicator,
  });

  final double bottomInset;
  final Widget Function(BuildContext context, bool compact) builder;
  final Widget? indicator;

  static double heightFor(double bottomInset) => 64 + math.max(8, bottomInset);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: heightFor(bottomInset),
    child: Padding(
      padding: EdgeInsets.fromLTRB(12, 8, 12, math.max(8, bottomInset)),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x24FFFFFF),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: const Color(0x26FFFFFF)),
            ),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: LayoutBuilder(
                    builder: (context, constraints) =>
                        builder(context, constraints.maxWidth < 288),
                  ),
                ),
                if (indicator != null)
                  Positioned(top: 0, left: 0, right: 0, child: indicator!),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
