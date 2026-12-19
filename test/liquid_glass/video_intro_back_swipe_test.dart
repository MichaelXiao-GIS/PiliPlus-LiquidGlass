import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart' show popScope;
import 'package:PiliPlus/common/widgets/liquid_glass/glass_platform.dart';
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
              final width = VideoPaneWidth.landscape(size);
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
                          child: ValueListenableBuilder(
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
                                      itemBuilder: (_, i) =>
                                          Center(child: Text('Part $i')),
                                    ),
                                  ),
                                ),
                                const SliverToBoxAdapter(
                                  child: SizedBox(height: 1000),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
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
  bool pad = true,
  bool reduceMotion = false,
  Transition transition = Transition.native,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1376, 1032);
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

  testWidgets('a wide phone does not gain an intro-wide back gesture', (
    tester,
  ) async {
    final video = await _open(tester, pad: false);
    await tester.dragFrom(_blank, const Offset(350, 0));
    await tester.pumpAndSettle();
    expect(video.popped, 0);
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
        await tester.timedDrag(
          find.text('Follow'),
          const Offset(260, 0),
          const Duration(milliseconds: 350),
        );
        await tester.pumpAndSettle();
        expect(video.taps, 0);
        expect(video.popped, 1);
      },
      variant: _ios,
    );
  }
}
