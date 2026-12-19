import 'package:PiliPlus/common/widgets/liquid_glass/glass_surface.dart';
import 'package:PiliPlus/common/widgets/progress_bar/audio_video_progress_bar.dart';
import 'package:PiliPlus/common/widgets/progress_bar/segment_progress_bar.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/pages/video/view_point/glass_chapter_panel.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/view/view.dart' show buildChapterBar;
import 'package:PiliPlus/plugin/pl_player/widgets/bottom_control.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/glass_chapter_bar.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/glass_player_controls.dart';
import 'package:PiliPlus/utils/feed_back.dart' as feedback;
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSwitch;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

const _ios = TargetPlatformVariant({TargetPlatform.iOS});

final _chapters = List.generate(
  40,
  (i) => ViewPointSegment(
    title: '第 $i 段：这是一个很长的分段标题，用于测试大字号下的布局',
    from: i * 15,
    to: (i + 1) * 15,
    end: (i + 1) / 40,
  ),
);

Finder _row(int i) => find.byKey(ValueKey('chapter-$i'));

class _Player extends Fake implements PlPlayerController {
  @override
  final showControls = true.obs;
  @override
  final buffered = 0.obs;
  @override
  final duration = 600.obs;
  @override
  bool get enableBlock => false;
  @override
  bool get showSeekPreview => false;
  @override
  bool get isFileSource => true;
  @override
  bool get showViewPoints => true;
  @override
  double? hoverDx;
  @override
  final position = 0.obs;
  @override
  final seekPosition = 0.obs;
  @override
  final isSeeking = false.obs;
  @override
  int get progress => isSeeking.value ? seekPosition.value : position.value;
  @override
  void onSeekStart(int seekFrom) {
    isSeeking.value = true;
    seekPosition.value = seekFrom;
  }

  @override
  void onSeekEnd() => isSeeking.value = false;
  @override
  Future<void> seekTo(Duration position) async => lastSeek = position;
  Duration? lastSeek;
}

class _Video extends Fake implements VideoDetailController {
  @override
  final _Player plPlayerController = _Player();
  @override
  final viewPointList = <ViewPointSegment>[].obs;
  @override
  final showVP = true.obs;
  @override
  final showDmTrendChart = false.obs;
}

void main() {
  for (final (size, safe, scale, width) in [
    (
      const Size(874, 402),
      const EdgeInsets.only(left: 62, right: 62, bottom: 20),
      1.0,
      312.0,
    ),
    (const Size(951, 669), const EdgeInsets.only(bottom: 34), 1.0, 352.0),
    (const Size(568, 320), EdgeInsets.zero, 2.5, null),
  ]) {
    testWidgets(
      'chapter panel floats inside safe area and reveals current row at $size',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var showProgress = true;
        var closed = false;
        final seeks = <Duration>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                padding: safe,
                viewPadding: safe,
                textScaler: TextScaler.linear(scale),
              ),
              child: StatefulBuilder(
                builder: (context, setState) => GlassChapterPanel(
                  segments: _chapters,
                  currentIndex: 30,
                  showProgress: showProgress,
                  onShowProgressChanged: (value) =>
                      setState(() => showProgress = value),
                  onSeek: seeks.add,
                  onClose: () => closed = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final panel = find.byKey(const ValueKey('glass-chapter-panel'));
        expect(tester.widget(panel), isA<GlassSurface>());
        final rect = tester.getRect(panel);
        if (width != null) expect(rect.width, width);
        expect(rect.right, lessThan(size.width - safe.right));
        expect(rect.right, greaterThan(size.width - safe.right - 40));
        expect(rect.top, greaterThan(safe.top));
        expect(rect.bottom, lessThan(size.height - safe.bottom));
        expect(find.text('分段信息'), findsOneWidget);
        expect(find.text('分段进度条'), findsOneWidget);
        expect(_row(30).hitTestable(), findsOneWidget);
        expect(tester.widget<Semantics>(_row(30)).properties.selected, isTrue);
        final heading = tester.getRect(find.text('分段信息'));
        await tester.scrollUntilVisible(_row(39), 160);
        await tester.pumpAndSettle();
        expect(tester.getRect(find.text('分段信息')), heading);
        expect(tester.widget<Semantics>(_row(39)).properties.selected, isFalse);

        final toggle = find.byType(CupertinoSwitch);
        expect(tester.widget<CupertinoSwitch>(toggle).value, isTrue);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(showProgress, isFalse);
        expect(tester.widget<CupertinoSwitch>(toggle).value, isFalse);
        expect(closed, isFalse);
        expect(seeks, isEmpty);

        expect(_row(39).hitTestable(), findsOneWidget);
        await tester.tap(_row(39));
        await tester.pumpAndSettle();
        expect(seeks, [const Duration(seconds: 585)]);
        await tester.tap(find.byTooltip('关闭'));
        await tester.pumpAndSettle();
        expect(closed, isTrue);
        expect(tester.takeException(), isNull);
      },
      variant: _ios,
    );
  }

  const uneven = [
    ViewPointSegment(title: '片头', from: 0, to: 1, end: 0.001),
    ViewPointSegment(title: '正片', from: 1, to: 999, end: 0.999),
    ViewPointSegment(title: '片尾', from: 999, to: 1000, end: 1),
  ];

  test('chapter changes at its start and stays selected at video end', () {
    expect(ViewPointSegment.indexAt(const [], 0), -1);
    expect(ViewPointSegment.indexAt(uneven, 0), 0);
    expect(ViewPointSegment.indexAt(uneven, 1), 1);
    expect(ViewPointSegment.indexAt(uneven, 998), 1);
    expect(ViewPointSegment.indexAt(uneven, 999), 2);
    expect(ViewPointSegment.indexAt(uneven, 1000), 2);
  });

  test('blank chapter names use a one-based fallback', () {
    expect(const ViewPointSegment(end: .5).displayTitle(0), '第 1 段');
    expect(
      const ViewPointSegment(end: 1, title: '  ').displayTitle(1),
      '第 2 段',
    );
  });

  testWidgets(
    'playing and scrubbing share the chapter highlight without rebuilding every tick',
    (tester) async {
      final video = _Video()..viewPointList.assignAll(uneven);
      final player = video.plPlayerController;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: Obx(() => buildChapterBar(video, glass: true, onSeek: null)),
          ),
        ),
      );
      GlassChapterBar bar() => tester.widget(find.byType(GlassChapterBar));
      expect(bar().currentIndex, 0);
      player.position.value = 1;
      await tester.pumpAndSettle();
      final middle = bar();
      expect(middle.currentIndex, 1);
      player.position.value = 888;
      await tester.pumpAndSettle();
      expect(bar(), same(middle));
      player.isSeeking.value = true;
      player.seekPosition.value = 999;
      await tester.pumpAndSettle();
      expect(bar().currentIndex, 2);
      player.seekPosition.value = 0;
      await tester.pumpAndSettle();
      expect(bar().currentIndex, 0);
      player.isSeeking.value = false;
      await tester.pumpAndSettle();
      expect(bar().currentIndex, 1);
      video.viewPointList[1] = const ViewPointSegment(
        title: '替换后的章节',
        from: 1,
        to: 999,
        end: .999,
      );
      await tester.pumpAndSettle();
      expect(find.text('替换后的章节'), findsOneWidget);
      expect(find.text('正片'), findsNothing);
    },
    variant: _ios,
  );

  testWidgets(
    'horizontal seek previews one row even if grabbed again mid-fade',
    (tester) async {
      final video = _Video()..viewPointList.assignAll(uneven);
      final player = video.plPlayerController;
      await tester.pumpWidget(
        MaterialApp(
          home: Stack(
            fit: StackFit.expand,
            children: [
              const SizedBox(key: ValueKey('frame')),
              Positioned(
                bottom: GlassChapterBar.edgeBottom,
                left: 0,
                right: 0,
                child: Obx(
                  () => buildChapterBar(
                    video,
                    glass: true,
                    edgeToEdge: true,
                    showTitles: player.isSeeking.value,
                    onSeek: null,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      final frame = find.byKey(const ValueKey('frame'));
      final bounds = tester.getRect(frame);
      final bar = find.byType(GlassChapterBar);
      final opacity = find.descendant(of: bar, matching: find.byType(Opacity));
      double alpha() => tester.widget<Opacity>(opacity).opacity;
      expect(find.text('正片'), findsNothing);
      player.onSeekStart(0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(alpha(), inExclusiveRange(0.0, 1.0));
      expect(tester.getRect(frame), bounds);
      player.seekPosition.value = 999;
      await tester.pump();
      expect(tester.widget<GlassChapterBar>(bar).currentIndex, 2);
      await tester.pumpAndSettle();
      player.position.value = 999;
      player.onSeekEnd();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final fading = alpha();
      expect(fading, inExclusiveRange(0.0, 1.0));
      player.onSeekStart(3);
      await tester.pump();
      expect(alpha(), closeTo(fading, .001));
      await tester.pump(const Duration(milliseconds: 40));
      expect(alpha(), greaterThan(fading));
      expect(find.text('正片'), findsOneWidget);
      expect(tester.widget<GlassChapterBar>(bar).currentIndex, 1);
      player.onSeekEnd();
      await tester.pumpAndSettle();
      expect(find.text('正片'), findsNothing);
      expect(tester.getRect(frame), bounds);
    },
    variant: _ios,
  );

  for (final size in const [Size(874, 402), Size(951, 669), Size(1376, 1032)]) {
    testWidgets(
      'expanded dock clears the thumb and keeps chapters aligned at $size',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        feedback.enableFeedback = false;
        final video = _Video()..viewPointList.assignAll(_chapters);
        final player = video.plPlayerController;
        final animation = AnimationController(vsync: tester, value: 1);
        addTearDown(animation.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: GlassPlayerChrome(
              animation: animation,
              header: const SizedBox.shrink(),
              footer: BottomControl(
                maxWidth: size.width,
                glassChapters: true,
                animCtr: animation,
                controller: player,
                videoDetailController: video,
                buildBottomControl: () => const SizedBox(height: 44),
              ),
            ),
          ),
        );
        final progress = find.byType(ProgressBar);
        final track = tester.getRect(progress);
        final bar = find.byType(GlassChapterBar);
        void checkTimeline(int index) {
          expect(tester.widget<GlassChapterBar>(bar).currentIndex, index);
          final slider = tester.widget<ProgressBar>(progress);
          expect(slider.chapterEnds, _chapters.take(39).map((c) => c.end));
          final title = find.byKey(ValueKey('chapter-label-$index'));
          final clearance =
              tester.getCenter(progress).dy - tester.getBottomLeft(title).dy;
          expect(clearance - slider.thumbRadius, greaterThanOrEqualTo(2));
          if (player.isSeeking.value) {
            expect(clearance, greaterThan(slider.thumbGlowRadius));
          }
        }

        checkTimeline(0);
        final gesture = await tester.startGesture(
          track.centerLeft + const Offset(4, 0),
        );
        for (final (point, index) in [
          (track.centerRight, 39),
          (track.centerLeft, 0),
          (track.center, 20),
        ]) {
          await gesture.moveTo(point);
          await tester.pumpAndSettle();
          expect(player.isSeeking.value, isTrue);
          checkTimeline(index);
        }
        await gesture.up();
        await tester.pumpAndSettle();
        expect(player.lastSeek, const Duration(seconds: 300));
        video.showVP.value = false;
        await tester.pumpAndSettle();
        expect(bar, findsNothing);
        expect(tester.widget<ProgressBar>(progress).chapterEnds, isEmpty);
        video.showVP.value = true;
        await tester.pumpAndSettle();
        expect(tester.widget<GlassChapterBar>(bar).currentIndex, 20);
      },
      variant: _ios,
    );
  }

  testWidgets(
    'the chapter route switches to the original sheet in portrait and dismisses outside',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(874, 402);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(Get.reset);
      await tester.pumpWidget(
        GetMaterialApp(
          home: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => PageUtils.showVideoBottomSheet(
                  context,
                  child: const Text('原布局'),
                  landscapeBuilder: (context) => GlassChapterPanel(
                    segments: uneven,
                    currentIndex: 1,
                    showProgress: true,
                    onShowProgressChanged: (_) {},
                    onSeek: (_) {},
                    onClose: () => Navigator.pop(context),
                  ),
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      expect(find.byType(GlassChapterPanel), findsOneWidget);
      tester.view.physicalSize = const Size(402, 874);
      await tester.pumpAndSettle();
      expect(find.byType(GlassChapterPanel), findsNothing);
      expect(find.text('原布局'), findsOneWidget);
      tester.view.physicalSize = const Size(568, 320);
      await tester.pumpAndSettle();
      expect(find.byType(GlassChapterPanel), findsOneWidget);
      await tester.tapAt(const Offset(30, 200));
      await tester.pumpAndSettle();
      expect(find.byType(GlassChapterPanel), findsNothing);
    },
    variant: _ios,
  );

  testWidgets(
    'tiny edge chapters keep separate tappable titles above the timeline',
    (tester) async {
      final seeks = <Duration>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 640,
              child: GlassChapterBar(
                segments: uneven,
                currentIndex: 1,
                onSeek: seeks.add,
              ),
            ),
          ),
        ),
      );
      final bar = tester.getRect(find.byType(GlassChapterBar));
      var previousRight = bar.left;
      for (final chapter in uneven) {
        final title = find.text(chapter.title!);
        final rect = tester.getRect(title);
        expect(rect.left, greaterThanOrEqualTo(previousRight));
        expect(rect.width, greaterThan(0));
        expect(rect.right, lessThanOrEqualTo(bar.right));
        previousRight = rect.right;
        await tester.tap(title);
        await tester.pumpAndSettle();
      }
      expect(seeks, [
        Duration.zero,
        const Duration(seconds: 1),
        const Duration(seconds: 999),
      ]);
    },
    variant: _ios,
  );

  testWidgets(
    'the opening title can borrow space without truncating or shifting on seek',
    (tester) async {
      const chapters = [
        ViewPointSegment(title: '适配维度说明', from: 0, to: 44, end: .03),
        ViewPointSegment(title: '微信、QQ', from: 44, to: 252, end: .172),
        ViewPointSegment(title: 'B站、抖音、红书、虎扑', from: 252, to: 1460, end: 1),
      ];
      Rect? opening;
      for (final current in [2, 0]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: GlassChapterBar(segments: chapters, currentIndex: current),
            ),
          ),
        );
        final text = find.text(chapters.first.title!);
        final paragraph = tester.renderObject<RenderParagraph>(text);
        expect(paragraph.didExceedMaxLines, isFalse);
        opening ??= tester.getRect(text);
        expect(tester.getRect(text), opening);
      }
    },
    variant: _ios,
  );

  testWidgets(
    'narrow timeline keeps the active title visible as playback advances',
    (tester) async {
      var playerTaps = 0;
      for (final i in [0, 19, 39]) {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => playerTaps++,
                  child: SizedBox(
                    width: 240,
                    child: GlassChapterBar(
                      segments: _chapters,
                      currentIndex: i,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final bar = tester.getRect(find.byType(GlassChapterBar));
        final active = tester.getRect(find.text(_chapters[i].title!));
        expect(active.width, greaterThan(0));
        expect(active.left, greaterThanOrEqualTo(bar.left));
        expect(active.right, lessThanOrEqualTo(bar.right));
        // A read-only title must not consume the player's tap.
        await tester.tapAt(active.center);
        await tester.pump();
      }
      expect(playerTaps, 3);
    },
    variant: _ios,
  );
}
