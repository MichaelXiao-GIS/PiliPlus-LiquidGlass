import 'dart:math' as math;
import 'dart:ui' show DisplayFeatureType;

import 'package:PiliPlus/common/widgets/liquid_glass/glass_platform.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_surface.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_window_geometry.dart';
import 'package:PiliPlus/pages/common/publish/publish_route.dart';
import 'package:material_ui/material_ui.dart';

bool _bottomSheet(Size size) => size.width < 600 && size.height >= size.width;

Future<void> showInlinePlayerMenu(
  BuildContext context, {
  required Widget child,
}) {
  final duration = GlassCapabilities.duration(context, 260);
  return Navigator.of(context, rootNavigator: true).push<void>(
    PublishRoute<void>(
      settings: RouteSettings(
        arguments: ModalRoute.of(context)?.settings.arguments,
      ),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: const Color(0x52000000),
      transitionDuration: duration,
      pageBuilder: (_, _, _) => child,
      transitionBuilder: (context, animation, _, child) {
        if (duration == Duration.zero) return child;
        final progress = animation.drive(
          CurveTween(curve: Curves.easeOutCubic),
        );
        return FadeTransition(
          opacity: progress,
          child: SlideTransition(
            position: progress.drive(
              Tween(
                begin: _bottomSheet(MediaQuery.sizeOf(context))
                    ? const Offset(0, .06)
                    : const Offset(.04, 0),
                end: Offset.zero,
              ),
            ),
            child: child,
          ),
        );
      },
    ),
  );
}

class InlinePlayerAction {
  const InlinePlayerAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class InlinePlayerMenu extends StatefulWidget {
  const InlinePlayerMenu({
    super.key,
    this.playerKey,
    required this.actions,
    required this.children,
  });

  final GlobalKey? playerKey;
  final List<InlinePlayerAction> actions;
  final List<Widget> children;

  @override
  State<InlinePlayerMenu> createState() => _InlinePlayerMenuState();
}

class _InlinePlayerMenuState extends State<InlinePlayerMenu> {
  static const _sheetInset = 12.0;
  static const _playerGap = 16.0;

  // Keep the header and a scrollable row usable even below a tall video.
  static const _minSheetHeight = 148.0;
  (Size, EdgeInsets, GlobalKey?)? _lastLayout;
  double? _playerBottom;

  void _measurePlayer(Size size, EdgeInsets padding) {
    // Use the same constraints as the sheet, including in resized windows.
    final layout = (size, padding, widget.playerKey);
    if (layout == _lastLayout) return;
    _lastLayout = layout;
    _playerBottom = null;
    if (widget.playerKey == null || !_bottomSheet(size)) return;

    // The player is on the previous route. Read its laid-out bounds once on
    // opening or resizing, outside layout and independent of playback ticks.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || layout != _lastLayout) return;
      final player = widget.playerKey?.currentContext?.findRenderObject();
      if (player is! RenderBox ||
          !player.attached ||
          !player.hasSize ||
          player.size.isEmpty) {
        return;
      }
      final overlay = Navigator.of(context, rootNavigator: true).overlay!;
      final bottom = player
          .localToGlobal(
            Offset(0, player.size.height),
            ancestor: overlay.context.findRenderObject(),
          )
          .dy;
      if (bottom.isFinite &&
          bottom > 0 &&
          bottom != padding.top + size.width * 9 / 16) {
        setState(() => _playerBottom = bottom);
      }
    });
  }

  // A corner camera can reserve a full vertical strip on the outer display.
  // Reclaim that strip only below a known cutout, clear of any system bar.
  Rect _region(BuildContext context, MediaQueryData data, Size size) {
    final safe = data.viewPadding;
    var region = safe.deflateRect(Offset.zero & size);
    if (_bottomSheet(size)) {
      final bottom = _playerBottom ?? safe.top + size.width * 9 / 16;
      // Padding below adds the sheet inset on both vertical edges.
      final top = math.max(
        region.top,
        math.min(
          bottom + _playerGap - _sheetInset,
          region.bottom - _minSheetHeight - 2 * _sheetInset,
        ),
      );
      region = Rect.fromLTRB(region.left, top, region.right, region.bottom);
      final window = GlassCapabilities.of(context).window;
      final band = Rect.fromLTRB(0, top, size.width, region.bottom);
      if (!window.statusBarBounds(data).overlaps(band) &&
          !(window.tabRailBounds(data)?.overlaps(band) ?? false)) {
        for (final feature in data.displayFeatures) {
          final bounds = feature.bounds;
          if (feature.type != DisplayFeatureType.cutout ||
              bounds.bottom > top ||
              bounds.isEmpty) {
            continue;
          }
          if (bounds.left >= size.width - safe.right) {
            region = Rect.fromLTRB(region.left, top, size.width, region.bottom);
          } else if (bounds.right <= safe.left) {
            region = Rect.fromLTRB(0, top, region.right, region.bottom);
          }
        }
      }
    }
    for (final feature in data.displayFeatures) {
      if (!feature.bounds.overlaps(region)) continue;
      region = glassControlRegion(
        data.copyWith(displayFeatures: [feature]),
        region,
        feature.bounds.width > region.width / 2
            ? Axis.vertical
            : Axis.horizontal,
      );
    }
    return region;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final data = MediaQuery.of(context);
      final size = constraints.biggest;
      _measurePlayer(size, data.viewPadding);
      final bottom = _bottomSheet(size);
      final region = _region(context, data, size);
      final gap = bottom ? _sheetInset : 16.0;
      return Padding(
        padding: EdgeInsets.fromLTRB(
          region.left + gap,
          region.top + gap,
          size.width - region.right + gap,
          size.height - region.bottom + gap,
        ),
        child: Align(
          alignment: bottom ? Alignment.bottomCenter : Alignment.centerRight,
          child: SizedBox(
            width: bottom ? 480 : (size.width * .4).clamp(316.0, 384.0),
            height: bottom ? 540 : 640,
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              removeTop: true,
              removeRight: true,
              removeBottom: true,
              child: _panel(context),
            ),
          ),
        ),
      );
    },
  );

  Widget _panel(BuildContext context) {
    final colors = ColorScheme.of(context);
    return GlassSurface(
      key: const ValueKey('inline-player-panel'),
      radius: 28,
      child: Material(
        color: colors.surface.withValues(alpha: .6),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '播放选项',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭播放选项',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: CircleAvatar(
                      radius: 15,
                      backgroundColor: colors.onSurface.withValues(
                        alpha: .09,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        color: colors.onSurface,
                        size: 19,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: colors.onSurface.withValues(alpha: .09),
            ),
            Expanded(
              child: ListTileTheme(
                data: ListTileThemeData(
                  minTileHeight: 48,
                  minLeadingWidth: 22,
                  horizontalTitleGap: 14,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                  ),
                  iconColor: colors.onSurfaceVariant,
                  textColor: colors.onSurface,
                ),
                child: ListView(
                  key: const ValueKey('inline-player-list'),
                  padding: EdgeInsets.zero,
                  children: [
                    if (widget.actions.isNotEmpty) _quickActions(context),
                    ...widget.children,
                  ],
                ),
              ),
            ),
            // Keep scrolling text inside the rounded bottom edge.
            const SizedBox(height: 14),
          ],
        ),
      ),
    );
  }

  Widget _quickActions(BuildContext context) {
    final actions = widget.actions;
    final colors = ColorScheme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final minWidth = MediaQuery.textScalerOf(context).scale(12) * 4 + 14;
          final columns = (constraints.maxWidth / minWidth).floor().clamp(
            1,
            actions.length,
          );
          final rows = (actions.length / columns).ceil();
          final width = constraints.maxWidth / (actions.length / rows).ceil();
          return Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (final action in actions)
                SizedBox(
                  width: width,
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: action.onTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 21,
                              backgroundColor: colors.primary.withValues(
                                alpha: .13,
                              ),
                              child: Icon(
                                action.icon,
                                size: 22,
                                color: colors.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              action.label,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class InlinePlayerMenuHeading extends StatelessWidget {
  const InlinePlayerMenuHeading(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 1, color: colors.onSurface.withValues(alpha: .12)),
          const SizedBox(height: 19),
          Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
