import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/liquid_glass/glass_platform.dart';
import 'package:PiliPlus/common/widgets/progress_bar/segment_progress_bar.dart';
import 'package:material_ui/material_ui.dart';

/// One row of chapter names above the seek track. Real time boundaries stay
/// on the track even when a short chapter needs room from its neighbours.
class GlassChapterBar extends StatelessWidget {
  const GlassChapterBar({
    super.key,
    required this.segments,
    required this.currentIndex,
    this.onSeek,
    this.edgeToEdge = false,
    this.showTitles = true,
  });

  final List<ViewPointSegment> segments;
  final int currentIndex;
  final ValueChanged<Duration>? onSeek;
  final bool edgeToEdge;
  final bool showTitles;

  static const height = 26.0;
  static const edgeBottom = -2.2;
  static const trackOffset = 4.25;

  static Widget _transition(BuildContext context, double t, Widget? child) {
    if (t == 0) return const SizedBox.shrink();
    return Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 4 * (1 - t)), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty) return const SizedBox.shrink();
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final opaque =
        GlassCapabilities.of(context).reduceTransparency ||
        MediaQuery.highContrastOf(context);
    final safe = MediaQuery.viewPaddingOf(context);
    final titles = LayoutBuilder(
      builder: (context, constraints) => _labels(
        constraints.maxWidth,
        scale,
        opaque,
        GlassCapabilities.duration(context, 95),
      ),
    );
    final duration = GlassCapabilities.duration(context, 160);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: -3.5,
            height: 3.5,
            child: CustomPaint(painter: _ChapterDividers(segments)),
          ),
          Positioned.fill(
            left: edgeToEdge ? math.max(20, safe.left) : 0,
            right: edgeToEdge ? math.max(20, safe.right) : 0,
            bottom: 3,
            // Reverse the same row on rapid re-grabs. Only the titles move.
            child: !edgeToEdge || duration == Duration.zero
                ? (showTitles ? titles : const SizedBox.shrink())
                : IgnorePointer(
                    ignoring: !showTitles,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: showTitles ? 1.0 : 0.0),
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      builder: _transition,
                      child: titles,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _labels(
    double width,
    TextScaler scale,
    bool opaque,
    Duration duration,
  ) {
    if (width <= 0) return const SizedBox.shrink();
    final active = currentIndex.clamp(0, segments.length - 1);
    final unit = scale.scale(11);
    const inset = 14.0; // Margin, border, padding and fractional glyph widths.
    final minLabel = unit * 4 + inset;
    final minActive = math.min(width, unit * 9 + inset);
    // In a dense timeline the window follows the playhead, including on drag.
    final count = math.min(
      segments.length,
      1 + ((width - minActive) / minLabel).floor(),
    );
    final first = (active - count ~/ 2).clamp(0, segments.length - count);
    final last = first + count - 1;
    // Reserve space for the actual names when they fit. In particular a short
    // intro shouldn't be truncated while longer chapters have room to spare.
    // Keep these widths stable across playback changes whenever possible.
    final widths = [
      for (var i = first; i <= last; i++)
        unit * segments[i].displayTitle(i).length.clamp(4, 12) + inset,
    ];
    var reserved = widths.reduce((a, b) => a + b);
    if (reserved > width) {
      widths.fillRange(0, count, minLabel);
      widths[active - first] = minActive;
      reserved = minLabel * (count - 1) + minActive;
    }
    final labels = <Widget>[];
    double left = 0;
    for (var i = first; i <= last; i++) {
      final end = segments[i].end;
      final ideal = count == segments.length && end.isFinite
          ? width * end
          : width * (i - first + 1) / count;
      final minimum = widths[i - first];
      reserved -= minimum;
      final right = i == last
          ? width
          : math.min(width - reserved, math.max(ideal, left + minimum));
      labels.add(
        SizedBox(
          key: ValueKey(i),
          width: right - left,
          child: _label(i, i == active, opaque, scale, duration),
        ),
      );
      left = right;
    }
    return Row(textDirection: TextDirection.ltr, children: labels);
  }

  Widget _label(
    int index,
    bool selected,
    bool opaque,
    TextScaler scale,
    Duration duration,
  ) {
    final segment = segments[index];
    final start = segment.from;
    final seek = onSeek;
    final enabled = start != null && seek != null;
    // Avoid a backdrop filter (and a platform view) for every changing title.
    final fill = selected ? const Color(0xff134661) : const Color(0xff14171d);
    final label = Semantics(
      key: ValueKey('chapter-label-$index'),
      selected: selected,
      button: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => seek(Duration(seconds: start)) : null,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: opaque ? fill : fill.withValues(alpha: selected ? .89 : .69),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? const Color(0x9963d8ff) : Colors.white24,
              width: .5,
            ),
          ),
          child: Text(
            segment.displayTitle(index),
            maxLines: 1,
            softWrap: false,
            textScaler: scale,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? const Color(0xffa8edff) : Colors.white,
              fontSize: 11,
              letterSpacing: 0,
              height: 1.15,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
    return enabled ? label : IgnorePointer(child: label);
  }
}

/// Absolute seeking on the thin, edge-to-edge track. A tap still opens the
/// controls. The horizontal recognizer can lose to a tap before drag start.
class GlassChapterScrubber extends StatefulWidget {
  const GlassChapterScrubber({
    super.key,
    required this.duration,
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
    required this.onCancel,
    this.onTap,
  });

  final Duration duration;
  final ValueChanged<Duration> onStart;
  final ValueChanged<Duration> onUpdate;
  final VoidCallback onEnd;
  final VoidCallback onCancel;
  final VoidCallback? onTap;

  @override
  State<GlassChapterScrubber> createState() => _GlassChapterScrubberState();
}

class _GlassChapterScrubberState extends State<GlassChapterScrubber> {
  bool _dragging = false;

  void _cancel() {
    if (!_dragging) return;
    _dragging = false;
    widget.onCancel();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 28,
    width: double.infinity,
    child: LayoutBuilder(
      builder: (_, constraints) {
        // Use the same round cap inset as the dividers and the progress bar.
        const cap = 3.5 / 2;
        final width = math.max(1.0, constraints.maxWidth - 2 * cap);
        Duration target(double x) =>
            widget.duration * ((x - cap) / width).clamp(0.0, 1.0);

        return Listener(
          // Flutter can report drag end for an already accepted pointer
          // that iOS cancels. Never commit that preview as a seek.
          onPointerCancel: (_) => _cancel(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            onHorizontalDragStart: (details) {
              _dragging = true;
              widget.onStart(target(details.localPosition.dx));
            },
            onHorizontalDragUpdate: (details) {
              if (_dragging) widget.onUpdate(target(details.localPosition.dx));
            },
            onHorizontalDragEnd: (_) {
              if (!_dragging) return;
              _dragging = false;
              widget.onEnd();
            },
            onHorizontalDragCancel: _cancel,
          ),
        );
      },
    ),
  );
}

class _ChapterDividers extends CustomPainter {
  const _ChapterDividers(this.segments);
  final List<ViewPointSegment> segments;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black87
      ..strokeWidth = 2;
    for (final segment in segments) {
      if (segment.end > 0 && segment.end < 1) {
        // Match the round caps in ProgressBar's thumb and drag calculation.
        final x = size.height / 2 + segment.end * (size.width - size.height);
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_ChapterDividers oldDelegate) =>
      segments != oldDelegate.segments;
}
