import 'package:PiliPlus/common/widgets/gesture/horizontal_drag_gesture_recognizer.dart'
    show InitialPositionMixin;
import 'package:PiliPlus/common/widgets/liquid_glass/glass_platform.dart';
import 'package:flutter/gestures.dart'
    show DragStartBehavior, HorizontalDragGestureRecognizer, PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:get/get.dart' show Get, GetNavigation, Transition;

/// Claim only rightward drags. Leftward drags must reach the parent tab view,
/// and horizontal lists inside the intro still get first refusal.
class _IntroBackDrag extends HorizontalDragGestureRecognizer
    with InitialPositionMixin {
  _IntroBackDrag() : super(supportedDevices: const {PointerDeviceKind.touch}) {
    onlyAcceptDragOnThreshold = true;
    dragStartBehavior = DragStartBehavior.down;
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      globalDistanceMoved >
          (lastPosition.global.dy - initialPosition!.dy).abs() * 1.5 &&
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      );
}

/// Interactive back navigation confined to the video introduction on iOS.
class VideoIntroBackSwipe extends StatefulWidget {
  const VideoIntroBackSwipe({
    super.key,
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  State<VideoIntroBackSwipe> createState() => _VideoIntroBackSwipeState();
}

class _VideoIntroBackSwipeState extends State<VideoIntroBackSwipe> {
  PageRoute<dynamic>? _route;
  Offset? _origin;
  double _distance = 0;
  double _routeWidth = 0;
  bool _interactive = false;

  void _start(DragStartDetails details) {
    _origin = details.globalPosition;
    _distance = 0;
  }

  void _update(DragUpdateDetails details) {
    final origin = _origin;
    if (origin == null) return;
    // Use screen coordinates because the page itself moves under the finger.
    final delta = details.globalPosition - origin;
    if (_route == null) {
      final route = ModalRoute.of(context);
      if (delta.dx <= 0 ||
          route is! PageRoute ||
          !route.isCurrent ||
          !route.popGestureEnabled ||
          route.popGestureInProgress) {
        _origin = null;
        return;
      }
      _route = route;
      _interactive = switch (Get.defaultTransition) {
        Transition.native ||
        Transition.cupertino ||
        Transition.cupertinoDialog =>
          GlassCapabilities.duration(context) != Duration.zero,
        _ => false,
      };
      if (_interactive) {
        // A split pane's MediaQuery can exclude insets. The whole route moves.
        _routeWidth = route.navigator!.overlay!.context.size!.width;
        route.handleStartBackGesture(progress: 1);
      }
    }
    _distance = delta.dx;
    if (_interactive) {
      _route!.handleUpdateBackGestureProgress(
        progress: (1 - _distance / _routeWidth).clamp(0.0, 1.0),
      );
    }
  }

  void _end(DragEndDetails details) {
    final route = _route;
    final velocity = details.velocity.pixelsPerSecond.dx;
    final threshold = (context.size!.width * .22).clamp(72.0, 150.0);
    final commit =
        _distance >= threshold && velocity > -400 ||
        _distance >= 44 && velocity >= 650;
    if (!commit ||
        route == null ||
        !route.isCurrent ||
        route.willHandlePopInternally ||
        route.popDisposition != RoutePopDisposition.pop) {
      _cancel();
      return;
    }
    _route = null;
    _origin = null;
    final navigator = route.navigator!;
    if (!_interactive) {
      navigator.maybePop();
      return;
    }
    // A normal pop reverses from the dragged position. The predictive-back
    // commit API would restart the reverse animation from full width.
    navigator.pop();
    route.completed.whenComplete(() {
      if (navigator.mounted) navigator.didStopUserGesture();
    });
  }

  void _cancel({bool afterLayout = false}) {
    final route = _route;
    _origin = null;
    _route = null;
    if (!_interactive || route == null) return;
    if (!afterLayout) {
      route.handleCancelBackGesture();
      return;
    }
    // Rotation or fullscreen can detach the recognizer without a pointer up.
    // Resume the route after layout, when it is safe to update the navigator.
    final navigator = route.navigator;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route.navigator != null) {
        route.handleCancelBackGesture();
      } else if (navigator != null && navigator.mounted) {
        navigator.didStopUserGesture();
      }
    });
  }

  @override
  void didUpdateWidget(VideoIntroBackSwipe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _cancel(afterLayout: true);
  }

  @override
  void dispose() {
    _cancel(afterLayout: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!GlassCapabilities.isIOS) return widget.child;
    return Listener(
      onPointerCancel: (_) => _cancel(),
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          if (widget.enabled)
            _IntroBackDrag:
                GestureRecognizerFactoryWithHandlers<_IntroBackDrag>(
                  _IntroBackDrag.new,
                  (drag) => drag
                    ..gestureSettings = MediaQuery.gestureSettingsOf(context)
                    ..onStart = _start
                    ..onUpdate = _update
                    ..onEnd = _end
                    ..onCancel = _cancel,
                ),
        },
        child: widget.child,
      ),
    );
  }
}
