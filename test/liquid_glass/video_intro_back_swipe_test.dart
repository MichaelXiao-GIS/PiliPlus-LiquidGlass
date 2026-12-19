import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart' show popScope;
import 'package:PiliPlus/common/widgets/gesture/horizontal_drag_gesture_recognizer.dart'
    show touchSlopH;
import 'package:PiliPlus/common/widgets/liquid_glass/glass_platform.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart'
    show kSpringDescription, tabBarView;
import 'package:PiliPlus/pages/video/widgets/video_detail_layout.dart';
import 'package:PiliPlus/pages/video/widgets/video_intro_back_swipe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class _VideoFixture {
  int popped = 0;
  int taps = 0;
  int seeks = 0;
  final scroll = ScrollController();
  final chapters = ScrollController();
  final canPop = ValueNotifier(true);
  final enabled = ValueNotifier(true);

  Widget app([Transition transition = Transition.native]) => GetMaterialApp(
    defaultTransition: transition,
    builder: (_, child) => GlassPlatformScope(child: child!),
    getPages: [
      GetPage(
        name: '/',
        page: () => Material(
          child: Center(
            child: TextButton(
              onPressed: () => Get.toNamed('/videoV'),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
      GetPage(
        name: '/videoV',
        page: () => Material(
          child: VideoDetailViewport(
            origin: Offset.zero,
            insets: EdgeInsets.zero,
            builder: (_, size) {
              final split = size.width > size.height;
              final width = split ? VideoPaneWidth.landscape(size) : size.width;
              final intro = ValueListenableBuilder(
                valueListenable: enabled,
                builder: (_, active, child) => VideoIntroBackSwipe(
                  enabled: active,
                  child: child!,
                ),
                child: CustomScrollView(
                  controller: scroll,
                  slivers: [
                    SliverToBoxAdapter(
                      child: TextButton(
                        onPressed: () => taps++,
                        child: const Text('Follow'),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 48,
                        child: ListView.builder(
                          controller: chapters,
                          scrollDirection: Axis.horizontal,
                          itemCount: 40,
                          itemExtent: 100,
                          itemBuilder: (_, i) => Center(child: Text('Part $i')),
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 1000),
                    ),
                  ],
                ),
              );
              return Row(
                children: [
                  SizedBox(
                    width: width,
                    child: Column(
                      children: [
                        ValueListenableBuilder(
                          valueListenable: canPop,
                          builder: (_, allowed, child) => popScope(
                            canPop: allowed,
                            onPopInvokedWithResult: (didPop, _) {
                              if (didPop) popped++;
                            },
                            child: child!,
                          ),
                          child: GestureDetector(
                            onHorizontalDragStart: (_) => seeks++,
                            child: Container(
                              height: width * 9 / 16,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        Expanded(
                          child: split
                              ? intro
                              : DefaultTabController(
                                  length: 2,
                                  child: tabBarView(
                                    deferToHorizontalChildren: true,
                                    children: [
                                      intro,
                                      const Center(child: Text('Comments')),
                                    ],
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  if (split)
                    const Expanded(
                      child: ColoredBox(
                        color: Colors.blueGrey,
                        child: SizedBox.expand(),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ],
  );

  void dispose() {
    chapters.dispose();
    scroll.dispose();
    canPop.dispose();
    enabled.dispose();
  }
}

const _ios = TargetPlatformVariant({TargetPlatform.iOS});
const _blank = Offset(380, 835);

Future<_VideoFixture> _open(
  WidgetTester tester, {
  Size size = const Size(1376, 1032),
  bool pad = true,
  bool reduceMotion = false,
  Transition transition = Transition.native,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(
      GlassCapabilities.channel,
      (call) async => {'isPad': pad, 'reduceMotion': reduceMotion},
    );
  addTearDown(
    () => messenger.setMockMethodCallHandler(GlassCapabilities.channel, null),
  );
  final video = _VideoFixture();
  addTearDown(video.dispose);
  await tester.pumpWidget(video.app(transition));
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  expect(find.text('Follow'), findsOneWidget);
  return video;
}

void main() {
  setUpAll(() {
    touchSlopH = 18;
    kSpringDescription = const ClampingScrollPhysics().spring;
  });
  tearDown(Get.reset);
  testWidgets('iPad blank intro follows right swipe, cancels, then pops once', (
    tester,
  ) async {
    final video = await _open(tester);
    final nav = Get.key.currentState!;
    final gesture = await tester.startGesture(_blank);
    await gesture.moveBy(const Offset(72, 0));
    await tester.pump();
    expect(nav.userGestureInProgress, isTrue);
    final intro = find.byType(VideoIntroBackSwipe);
    expect(tester.getTopLeft(intro).dx, closeTo(72, 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(intro).dx, 0);
    expect(nav.userGestureInProgress, isFalse);
    expect(video.popped, 0);

    await tester.timedDragFrom(
      _blank,
      const Offset(215, 3),
      const Duration(milliseconds: 650),
    );
    await tester.pumpAndSettle();
    expect(video.popped, 1);
    expect(find.text('Open'), findsOneWidget);
    expect(nav.userGestureInProgress, isFalse);
  }, variant: _ios);

  testWidgets(
    'taps, nested scrolling, the player and right column keep their gestures',
    (tester) async {
      final video = await _open(tester);
      await tester.tap(find.text('Follow'));
      expect(video.taps, 1);
      await tester.drag(find.text('Part 3'), const Offset(-260, 0));
      await tester.pumpAndSettle();
      final offset = video.chapters.offset;
      expect(offset, greaterThan(200));
      await tester.dragFrom(const Offset(350, 615), const Offset(210, 0));
      await tester.pumpAndSettle();
      expect(video.chapters.offset, lessThan(offset));
      await tester.dragFrom(_blank, const Offset(12, -230));
      await tester.pumpAndSettle();
      expect(video.scroll.offset, greaterThan(180));
      await tester.dragFrom(const Offset(240, 200), const Offset(300, 0));
      await tester.dragFrom(const Offset(1060, 840), const Offset(230, 0));
      await tester.dragFrom(_blank, const Offset(-250, 0));
      await tester.pumpAndSettle();
      expect(video.seeks, 1);
      expect(video.popped, 0);
      expect(Get.key.currentState!.userGestureInProgress, isFalse);
    },
    variant: _ios,
  );

  testWidgets(
    'a cancelled touch, locked route and full screen do not leave the page',
    (tester) async {
      final video = await _open(tester);
      final gesture = await tester.startGesture(_blank);
      await gesture.moveBy(const Offset(265, 0));
      await tester.pump();
      await gesture.cancel();
      await tester.pumpAndSettle();
      video.canPop.value = false;
      await tester.pump();
      await tester.dragFrom(_blank, const Offset(265, 0));
      await tester.pumpAndSettle();
      video.canPop.value = true;
      video.enabled.value = false;
      await tester.pump();
      await tester.dragFrom(_blank, const Offset(265, 0));
      await tester.pumpAndSettle();
      expect(video.popped, 0);
      expect(Get.key.currentState!.userGestureInProgress, isFalse);
      expect(find.text('Follow'), findsOneWidget);
    },
    variant: _ios,
  );

  for (final size in const [
    Size(320, 568),
    Size(375, 667),
    Size(402, 874),
    Size(874, 402),
    Size(669, 951),
    Size(951, 669),
  ]) {
    for (final transition in [
      Transition.native,
      Transition.cupertino,
      Transition.cupertinoDialog,
    ]) {
      testWidgets(
        'phone $size $transition tracks, holds, reverses and pops once',
        (tester) async {
          final video = await _open(
            tester,
            pad: false,
            size: size,
            transition: transition,
          );
          final nav = Get.key.currentState!;
          final intro = find.byType(VideoIntroBackSwipe);
          final start = tester.getBottomLeft(intro) + const Offset(80, -18);
          final gesture = await tester.startGesture(start);
          await gesture.moveBy(const Offset(168, 0));
          await tester.pump();
          expect(nav.userGestureInProgress, isTrue);
          expect(tester.getTopLeft(intro).dx, closeTo(168, 1));
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.getTopLeft(intro).dx, closeTo(168, 1));
          await gesture.moveBy(const Offset(-120, 0));
          await tester.pump();
          expect(tester.getTopLeft(intro).dx, closeTo(48, 1));
          await gesture.up();
          await tester.pumpAndSettle();
          expect(tester.getTopLeft(intro).dx, 0);
          expect(video.popped, 0);
          expect(nav.userGestureInProgress, isFalse);
          await tester.timedDragFrom(
            start,
            const Offset(200, 2),
            const Duration(milliseconds: 600),
          );
          await tester.pumpAndSettle();
          expect(video.popped, 1);
          expect(find.text('Open'), findsOneWidget);
          expect(nav.userGestureInProgress, isFalse);
        },
        variant: _ios,
      );
    }
  }

  testWidgets(
    'phone preserves comments paging, taps, chapters, scroll and seek',
    (tester) async {
      final video = await _open(
        tester,
        pad: false,
        size: const Size(402, 874),
        transition: Transition.cupertino,
      );
      const blank = Offset(330, 650);
      await tester.dragFrom(blank, const Offset(-295, 0));
      await tester.pumpAndSettle();
      expect(find.text('Comments').hitTestable(), findsOneWidget);
      await tester.dragFrom(const Offset(60, 650), const Offset(295, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Follow'));
      expect(video.taps, 1);
      final chapters = tester.getCenter(find.byType(ListView));
      await tester.dragFrom(chapters, const Offset(-165, 0));
      await tester.pumpAndSettle();
      final offset = video.chapters.offset;
      expect(offset, greaterThan(100));
      await tester.dragFrom(chapters, const Offset(150, 0));
      await tester.pumpAndSettle();
      expect(video.chapters.offset, lessThan(offset));
      await tester.dragFrom(blank, const Offset(5, -230));
      await tester.pumpAndSettle();
      expect(video.scroll.offset, greaterThan(180));
      await tester.dragFrom(const Offset(80, 140), const Offset(190, 0));
      await tester.pumpAndSettle();
      expect(video.seeks, 1);
      expect(video.popped, 0);
      expect(Get.key.currentState!.userGestureInProgress, isFalse);
    },
    variant: _ios,
  );

  testWidgets('sensitive tabs still allow gradual intro and episode drags', (
    tester,
  ) async {
    touchSlopH = 6;
    addTearDown(() => touchSlopH = 18);
    final video = await _open(
      tester,
      pad: false,
      size: const Size(402, 874),
      transition: Transition.cupertino,
    );
    Future<void> slowDrag(Offset from, double step) async {
      final touch = await tester.startGesture(from);
      for (var i = 0; i < 28; i++) {
        await touch.moveBy(Offset(step, 0));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await touch.up();
      await tester.pumpAndSettle();
    }

    await slowDrag(tester.getCenter(find.byType(ListView)), -6);
    expect(video.chapters.offset, greaterThan(100));
    expect(find.text('Follow').hitTestable(), findsOneWidget);
    await slowDrag(const Offset(54, 650), 6);
    expect(video.popped, 1);
  }, variant: _ios);

  testWidgets('switching to fullscreen mid-swipe releases navigation', (
    tester,
  ) async {
    final video = await _open(tester);
    final gesture = await tester.startGesture(_blank);
    await gesture.moveBy(const Offset(190, 0));
    await tester.pump();
    expect(Get.key.currentState!.userGestureInProgress, isTrue);
    video.enabled.value = false;
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(video.popped, 0);
    expect(Get.key.currentState!.userGestureInProgress, isFalse);
    expect(tester.getTopLeft(find.byType(VideoIntroBackSwipe)).dx, 0);
  }, variant: _ios);

  testWidgets('local sheet history blocks swiping the video page away', (
    tester,
  ) async {
    final video = await _open(tester);
    final entry = LocalHistoryEntry();
    (Get.rawRoute! as ModalRoute).addLocalHistoryEntry(entry);
    await tester.dragFrom(_blank, const Offset(230, 0));
    await tester.pumpAndSettle();
    expect(video.popped, 0);
    expect(Get.key.currentState!.userGestureInProgress, isFalse);
    expect((Get.rawRoute! as ModalRoute).willHandlePopInternally, isTrue);
    entry.remove();
    await tester.flingFrom(_blank, const Offset(106, 0), 1100);
    await tester.pumpAndSettle();
    expect(video.popped, 1);
  }, variant: _ios);

  testWidgets('iPad preserves the existing edge recognizer', (tester) async {
    final video = await _open(tester);
    await tester.timedDragFrom(
      const Offset(1, 835),
      const Offset(830, 0),
      const Duration(milliseconds: 450),
    );
    await tester.pumpAndSettle();
    expect(video.popped, 1);
    expect(Get.key.currentState!.userGestureInProgress, isFalse);
  }, variant: _ios);

  for (final transition in [Transition.native, Transition.fadeIn]) {
    testWidgets(
      'returns from the action row with $transition without interactive motion',
      (tester) async {
        final video = await _open(
          tester,
          transition: transition,
          reduceMotion: transition == Transition.native,
        );
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Follow')),
        );
        await gesture.moveBy(const Offset(260, 0));
        await tester.pump(const Duration(milliseconds: 350));
        expect(Get.key.currentState!.userGestureInProgress, isFalse);
        expect(tester.getTopLeft(find.byType(VideoIntroBackSwipe)).dx, 0);
        expect(video.popped, 0);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(video.taps, 0);
        expect(video.popped, 1);
      },
      variant: _ios,
    );
  }
}
