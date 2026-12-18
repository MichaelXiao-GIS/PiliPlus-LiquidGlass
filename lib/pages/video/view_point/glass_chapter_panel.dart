import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_surface.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_window_geometry.dart';
import 'package:PiliPlus/common/widgets/progress_bar/segment_progress_bar.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSwitch;
import 'package:material_ui/material_ui.dart';

class GlassChapterPanel extends StatefulWidget {
  const GlassChapterPanel({
    super.key,
    required this.segments,
    required this.currentIndex,
    required this.showProgress,
    required this.onShowProgressChanged,
    required this.onSeek,
    required this.onClose,
  });

  final List<ViewPointSegment> segments;
  final int currentIndex;
  final bool showProgress;
  final ValueChanged<bool> onShowProgressChanged;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onClose;

  @override
  State<GlassChapterPanel> createState() => _GlassChapterPanelState();
}

class _GlassChapterPanelState extends State<GlassChapterPanel> {
  static final _theme = ThemeData.dark();
  static const _accent = Color(0xFF61D8FF);
  static const _headerHeight = 52.0;
  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final data = MediaQuery.of(context);
      final size = constraints.biggest;
      final safe = data.viewPadding;
      // Keep the player's progress track and its chapter labels visible.
      var region = Rect.fromLTRB(
        safe.left,
        safe.top,
        size.width - safe.right,
        size.height - math.max(30, safe.bottom + 12),
      );
      for (final feature in data.displayFeatures) {
        final block = feature.bounds;
        if (!block.overlaps(region)) continue;
        region = glassControlRegion(
          data.copyWith(displayFeatures: [feature]),
          region,
          block.width > region.width / 2 ? Axis.vertical : Axis.horizontal,
        );
      }
      region = region.deflate(10);
      if (region.width < 190 || region.height < _headerHeight + 6) {
        return const SizedBox.shrink();
      }

      final wide = size.shortestSide >= 600;
      final width = math.min(region.width, wide ? 352.0 : 312.0);
      final thumbnail = math.min(width * .32, wide ? 112.0 : 88.0);
      final scale = data.textScaler;
      final extent = math.max(
        wide ? 84.0 : 72.0,
        (scale.scale(14) * 2.5 + scale.scale(12) * 1.25).ceilToDouble() + 20,
      );
      final count = widget.segments.length;
      final listHeight = math.min(
        region.height - _headerHeight - 6,
        math.min(count, wide ? 6 : 4) * extent,
      );
      // Only position on opening. Playback updates must not interrupt reading.
      _scroll ??= ScrollController(
        initialScrollOffset:
            ((widget.currentIndex - (listHeight / extent ~/ 2)) * extent).clamp(
              0.0,
              count * extent - listHeight,
            ),
        keepScrollOffset: false,
      );

      return Padding(
        padding: EdgeInsets.fromLTRB(
          region.left,
          region.top,
          size.width - region.right,
          size.height - region.bottom,
        ),
        child: Align(
          alignment: Alignment.centerRight,
          child: SizedBox(
            width: width,
            height: _headerHeight + listHeight + 6,
            child: Theme(
              data: _theme,
              child: GlassSurface(
                key: const ValueKey('glass-chapter-panel'),
                radius: 21,
                child: Material(
                  color: const Color(0x33101620),
                  child: Column(
                    children: [
                      _header(),
                      Expanded(
                        child: ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          itemExtent: extent,
                          itemCount: count,
                          itemBuilder: (_, index) => _chapter(index, thumbnail),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _header() => SizedBox(
    height: _headerHeight,
    child: Padding(
      padding: const EdgeInsets.only(left: 16, right: 4),
      child: Row(
        children: [
          const Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '分段信息',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: MergeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.onShowProgressChanged(!widget.showProgress),
                child: SizedBox(
                  height: 44,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '分段进度条',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ),
                      Transform.scale(
                        scale: .8,
                        child: CupertinoSwitch(
                          activeTrackColor: const Color(0xFF27B8F5),
                          value: widget.showProgress,
                          onChanged: widget.onShowProgressChanged,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: '关闭',
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            padding: EdgeInsets.zero,
            onPressed: widget.onClose,
            icon: const CircleAvatar(
              radius: 15,
              backgroundColor: Colors.white12,
              child: Icon(Icons.close_rounded, size: 18, color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _chapter(int index, double thumbnail) {
    final segment = widget.segments[index];
    final current = index == widget.currentIndex;
    final from = segment.from;
    final time = [
      if (from != null) DurationUtils.formatDuration(from),
      if (segment.to != null) DurationUtils.formatDuration(segment.to),
    ].join(' – ');
    final radius = BorderRadius.circular(14);
    return Semantics(
      key: ValueKey('chapter-$index'),
      selected: current,
      button: true,
      enabled: from != null,
      child: Material(
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: current
              ? const BorderSide(color: Color(0x4461CBFF), width: .5)
              : BorderSide.none,
        ),
        color: current ? const Color(0x3361CBFF) : Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: from == null
              ? null
              : () => widget.onSeek(Duration(seconds: from)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: NetworkImgLayer(
                    src: segment.url,
                    width: thumbnail,
                    height: thumbnail * 9 / 16,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        segment.displayTitle(index),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.25,
                          fontWeight: current
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: current ? _accent : Colors.white,
                        ),
                      ),
                      if (time.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (current) ...[
                                const Icon(
                                  Icons.equalizer_rounded,
                                  color: _accent,
                                  size: 15,
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                time,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.25,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
