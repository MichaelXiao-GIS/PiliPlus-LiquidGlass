import 'package:PiliPlus/common/widgets/liquid_glass/glass_feathered_backdrop.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_platform.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_window_geometry.dart';
import 'package:material_ui/material_ui.dart';

/// A separate instance belongs to each main destination. Scroll direction does
/// not change the state: only returning near the top expands the navigation.
class GlassScrollController extends ChangeNotifier {
  double _blur = 0;
  final _compact = ValueNotifier(false);
  ScrollPosition? Function()? _readPosition;

  double get blur => _blur;
  bool get compact => _compact.value;
  Listenable get compactChanges => _compact;

  /// Only the selected, still-mounted vertical feed can answer a native tap.
  ScrollPosition? get position => _readPosition?.call();

  void update(double offset) {
    final blur = (offset / 64).clamp(0.0, 1.0);
    final compact = _compact.value ? offset > 12 : offset >= 64;
    if (blur == _blur && compact == _compact.value) return;
    _blur = blur;
    _compact.value = compact;
    notifyListeners();
  }

  @override
  void dispose() {
    _compact.dispose();
    super.dispose();
  }
}

class GlassScrollScope extends InheritedWidget {
  const GlassScrollScope({
    super.key,
    required this.controller,
    this.compact = true,
    required super.child,
  });

  final GlassScrollController controller;
  final bool compact;

  static bool compactOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassScrollScope>()?.compact ??
      false;

  static GlassScrollController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<GlassScrollScope>()
      ?.controller;

  @override
  bool updateShouldNotify(GlassScrollScope oldWidget) =>
      controller != oldWidget.controller || compact != oldWidget.compact;
}

enum GlassScrollInset { top, pinnedTop }

/// The content inset stays stable while the height of a pinned header animates.

class GlassScrollInsets extends InheritedModel<GlassScrollInset> {
  const GlassScrollInsets({
    super.key,
    required this.top,
    this.pinnedTop = 0,
    required super.child,
  });

  final double top;
  final double pinnedTop;

  static double topOf(BuildContext context) =>
      InheritedModel.inheritFrom<GlassScrollInsets>(
        context,
        aspect: GlassScrollInset.top,
      )?.top ??
      0;

  static double pinnedTopOf(BuildContext context) =>
      InheritedModel.inheritFrom<GlassScrollInsets>(
        context,
        aspect: GlassScrollInset.pinnedTop,
      )?.pinnedTop ??
      0;

  @override
  bool updateShouldNotify(GlassScrollInsets oldWidget) =>
      top != oldWidget.top || pinnedTop != oldWidget.pinnedTop;

  @override
  bool updateShouldNotifyDependent(
    GlassScrollInsets oldWidget,
    Set<GlassScrollInset> dependencies,
  ) =>
      (top != oldWidget.top && dependencies.contains(GlassScrollInset.top)) ||
      (pinnedTop != oldWidget.pinnedTop &&
          dependencies.contains(GlassScrollInset.pinnedTop));
}

class GlassScrollSpacer extends StatelessWidget {
  const GlassScrollSpacer({super.key, this.pinned = false});

  /// Let subsequent pinned controls stack below the floating app header.
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final top = GlassScrollInsets.topOf(context);
    if (pinned && top > 0) {
      return SliverPersistentHeader(
        pinned: true,
        delegate: _GlassScrollSpacerDelegate(
          top,
          GlassScrollInsets.pinnedTopOf(context).clamp(0.0, top),
        ),
      );
    }
    return SliverToBoxAdapter(child: SizedBox(height: top));
  }
}

class _GlassScrollSpacerDelegate extends SliverPersistentHeaderDelegate {
  const _GlassScrollSpacerDelegate(this.maxExtent, this.minExtent);

  @override
  final double maxExtent;
  @override
  final double minExtent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => const IgnorePointer(child: SizedBox.expand());

  @override
  bool shouldRebuild(_GlassScrollSpacerDelegate oldDelegate) =>
      maxExtent != oldDelegate.maxExtent || minExtent != oldDelegate.minExtent;
}

/// Each category keeps its own offset, including while it is kept alive.
class GlassScrollBody extends StatefulWidget {
  const GlassScrollBody({
    super.key,
    this.active = true,
    required this.child,
  }) : tabController = null,
       tabIndex = null;

  /// Listen inside the retained tab: TabBarView can cache its children while
  /// animating, so rebuilding the parent is not a reliable activity signal.
  const GlassScrollBody.tab({
    super.key,
    required TabController controller,
    required int index,
    required this.child,
  }) : tabController = controller,
       tabIndex = index,
       active = true;

  final bool active;
  final TabController? tabController;
  final int? tabIndex;
  final Widget child;

  @override
  State<GlassScrollBody> createState() => _GlassScrollBodyState();
}

class _GlassScrollBodyState extends State<GlassScrollBody> {
  GlassScrollController? _controller;
  ScrollableState? _scrollable;
  double? _offset;
  bool _parentActive = true;
  bool _wasSelected = true;
  bool get _selected =>
      widget.tabController == null ||
      widget.tabController!.index == widget.tabIndex;
  bool get _active => widget.active && _parentActive && _selected;

  ScrollPosition? _readPosition() {
    final scrollable = _scrollable;
    return mounted && _active && scrollable != null && scrollable.mounted
        ? scrollable.position
        : null;
  }

  void _detachPosition() {
    if (_controller?._readPosition == _readPosition) {
      _controller?._readPosition = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _wasSelected = _selected;
    widget.tabController?.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (_wasSelected == _selected) return;
    setState(() => _wasSelected = _selected);
    if (_selected) _restore();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _detachPosition();
    _controller = GlassScrollScope.maybeOf(context);
    _parentActive =
        context.dependOnInheritedWidgetOfExactType<_ScrollActivity>()?.active ??
        true;
    _restore();
  }

  @override
  void didUpdateWidget(GlassScrollBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tabController != oldWidget.tabController) {
      oldWidget.tabController?.removeListener(_onTabChanged);
      widget.tabController?.addListener(_onTabChanged);
    }
    if (_wasSelected != _selected) {
      _wasSelected = _selected;
      if (_selected) _restore();
    }
    if (widget.active && !oldWidget.active) _restore();
  }

  void _restore() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_active) return;
      // A kept-alive viewport can restore/correct its position without a new
      // user scroll. Read the live metrics instead of replaying an old offset.
      final scrollable = _scrollable;
      if (scrollable != null &&
          scrollable.mounted &&
          scrollable.position.hasContentDimensions) {
        _updateMetrics(scrollable.position);
      } else if (_offset case final offset?) {
        _controller?.update(offset);
      }
    });
  }

  @override
  void dispose() {
    _detachPosition();
    widget.tabController?.removeListener(_onTabChanged);
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    // Ignore carousels, nested comment lists and the enclosing page switcher.
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    _rememberScrollable(notification.context);
    _updateMetrics(notification.metrics);
    return false;
  }

  void _rememberScrollable(BuildContext? context) {
    if (context != null) {
      _scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
    }
  }

  void _updateMetrics(ScrollMetrics metrics) {
    final extent = metrics.maxScrollExtent - metrics.minScrollExtent;
    _offset = extent <= 0
        ? 0
        : (metrics.pixels - metrics.minScrollExtent).clamp(0.0, extent);
    if (_active) {
      if (_scrollable != null) _controller?._readPosition = _readPosition;
      _controller?.update(_offset!);
    }
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (notification) {
            if (notification.depth == 0 &&
                notification.metrics.axis == Axis.vertical) {
              _rememberScrollable(notification.context);
              _updateMetrics(notification.metrics);
            }
            return false;
          },
          child: _ScrollActivity(active: _active, child: widget.child),
        ),
      );
}

class _ScrollActivity extends InheritedWidget {
  const _ScrollActivity({required this.active, required super.child});
  final bool active;
  @override
  bool updateShouldNotify(_ScrollActivity oldWidget) =>
      active != oldWidget.active;
}

/// Full-width scroll-edge material. Unlike a glass control, this has no rounded
/// outline, and it must sample the real content beneath the safe area.
class GlassScrollPage extends StatelessWidget {
  static const double bottomFeatherExtent = 28;

  const GlassScrollPage({
    super.key,
    required this.header,
    required this.headerExtent,
    this.contentHeaderExtent,
    required this.body,
  });

  final Widget header;
  final double headerExtent;

  /// Keep the initial content inset stable while the controls move upward.
  final double? contentHeaderExtent;
  final Widget body;

  static bool enabled(BuildContext context) =>
      GlassCapabilities.isIOS && GlassScrollScope.compactOf(context);

  @override
  Widget build(BuildContext context) {
    final controller = GlassScrollScope.maybeOf(context)!;
    final top = MediaQuery.viewPaddingOf(context).top;
    final extent = top + headerExtent;
    final width = MediaQuery.sizeOf(context).width;
    final region = glassControlRegion(
      MediaQuery.of(context),
      Rect.fromLTWH(0, top, width, headerExtent),
      Axis.horizontal,
    );
    final colors = ColorScheme.of(context);
    final opaque =
        GlassCapabilities.of(context).reduceTransparency ||
        MediaQuery.highContrastOf(context);
    return Stack(
      children: [
        Positioned.fill(
          child: GlassScrollInsets(
            top: top + (contentHeaderExtent ?? headerExtent),
            pinnedTop: extent,
            child: body,
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: extent,
          child: AnimatedBuilder(
            animation: controller,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                region.left,
                top,
                width - region.right,
                0,
              ),
              child: SizedBox(height: headerExtent, child: header),
            ),
            builder: (context, child) => Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  bottom: -bottomFeatherExtent,
                  child: IgnorePointer(
                    child: GlassFeatheredBackdrop(
                      solidExtent: extent - 4,
                      blur: controller.blur,
                      color: colors.surface,
                      opaque: opaque,
                    ),
                  ),
                ),
                child!,
              ],
            ),
          ),
        ),
      ],
    );
  }
}
