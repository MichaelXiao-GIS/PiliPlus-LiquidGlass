import 'package:PiliPlus/common/widgets/progress_bar/audio_video_progress_bar.dart';
import 'package:PiliPlus/common/widgets/progress_bar/segment_progress_bar.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/glass_chapter_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _phone = Size(874, 402);
const _chapters = [
  ViewPointSegment(title: '片头', from: 0, to: 4, end: .04),
  ViewPointSegment(title: '正片', from: 4, to: 50, end: .5),
  ViewPointSegment(title: '片尾', from: 50, to: 100, end: 1),
];

class _ScrubLog {
  final starts = <Duration>[];
  final updates = <Duration>[];
  int ends = 0;
  int cancels = 0;
  int taps = 0;
}

Future<_ScrubLog> _mount(
  WidgetTester tester,
  Size size, {
  bool disableAnimations = false,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final log = _ScrubLog();
  Duration? preview;
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          viewPadding: const EdgeInsets.symmetric(horizontal: 48),
          disableAnimations: disableAnimations,
        ),
        child: Stack(
          children: [
            Positioned(
              bottom: GlassChapterBar.edgeBottom,
              left: 0,
              right: 0,
              child: StatefulBuilder(
                builder: (context, setState) => Stack(
                  alignment: Alignment.bottomCenter,
                  clipBehavior: Clip.none,
                  children: [
                    ProgressBar(
                      progress: preview?.inSeconds ?? 0,
                      total: 100,
                      chapterEnds: GlassChapterBar.dividers(_chapters),
                      barHeight: 3.5,
                      thumbRadius: 2.5,
                      baseBarColor: Colors.grey,
                      bufferedBarColor: Colors.white,
                      progressBarColor: Colors.blue,
                      thumbColor: Colors.blue,
                      thumbGlowColor: Colors.transparent,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: GlassChapterBar.trackOffset,
                      ),
                      child: GlassChapterBar(
                        segments: _chapters,
                        currentIndex: ViewPointSegment.indexAt(
                          _chapters,
                          preview?.inSeconds ?? 0,
                        ),
                        edgeToEdge: true,
                        showTitles: preview != null,
                      ),
                    ),
                    GlassChapterScrubber(
                      duration: const Duration(seconds: 100),
                      onStart: (target) {
                        log.starts.add(target);
                        setState(() => preview = target);
                      },
                      onUpdate: (target) {
                        log.updates.add(target);
                        setState(() => preview = target);
                      },
                      onEnd: () {
                        log.ends++;
                        setState(() => preview = null);
                      },
                      onCancel: () {
                        log.cancels++;
                        setState(() => preview = null);
                      },
                      onTap: () => log.taps++,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return log;
}

// The timeline runs between the centres of the two rounded 3.5 pt caps.
Offset _at(Size size, double fraction) =>
    Offset(1.75 + (size.width - 3.5) * fraction, size.height - 10);

void _expectHighlight(WidgetTester tester, int index) {
  for (var i = 0; i < _chapters.length; i++) {
    final label = find.byKey(ValueKey('chapter-label-$i'));
    expect(tester.widget<Semantics>(label).properties.selected, i == index);
  }
}

void main() {
  for (final size in [_phone, const Size(951, 669), const Size(1376, 1032)]) {
    testWidgets('edge drag previews chapters at absolute times on $size', (
      tester,
    ) async {
      final log = await _mount(tester, size);
      final scrubber = find.byType(GlassChapterScrubber);
      final hitBox = tester.getRect(scrubber);
      expect(hitBox.size, Size(size.width, 28));
      expect(hitBox.bottom, closeTo(size.height + 2.2, .001));
      expect(find.byType(Text), findsNothing);
      final progress = find.byType(ProgressBar);
      final track = tester.getRect(progress);
      final slider = tester.widget<ProgressBar>(progress);
      expect(track.width, size.width);
      void checkClearance() {
        final label = find.byKey(const ValueKey('chapter-label-1'));
        expect(
          tester.getBottomLeft(label).dy,
          lessThan(track.center.dy - slider.thumbRadius),
        );
      }

      final drag = await tester.startGesture(_at(size, .12));
      await drag.moveTo(_at(size, .25));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      checkClearance();
      await tester.pumpAndSettle();
      expect(log.starts, hasLength(1));
      expect(log.starts.single, const Duration(seconds: 25));
      _expectHighlight(tester, 1);
      expect(tester.getRect(scrubber), hitBox);
      expect(tester.getRect(progress), track);

      await drag.moveTo(_at(size, .4975));
      await tester.pump();
      expect(log.updates.last.inMilliseconds, closeTo(49750, 1));
      _expectHighlight(tester, 1);
      await drag.moveTo(_at(size, .5));
      await tester.pump();
      _expectHighlight(tester, 2);
      // At 50%, the second divider passes through the thumb centre.
      final center = track.size.center(Offset.zero);
      final half = Offset(0, slider.barHeight / 2);
      expect(
        tester.renderObject(progress),
        paints
          ..line() // base
          ..line() // buffer
          ..line() // elapsed
          ..line() // intro
          ..line(p1: center - half, p2: center + half)
          ..circle(x: center.dx, y: center.dy, radius: slider.thumbRadius),
      );

      // The intro label is wider than its actual span on the timeline.
      await drag.moveTo(_at(size, .04));
      await tester.pump();
      _expectHighlight(tester, 1);
      await drag.moveTo(_at(size, -.05));
      await tester.pump();
      expect(log.updates.last, Duration.zero);
      _expectHighlight(tester, 0);
      await drag.moveTo(_at(size, 1.05));
      await tester.pump();
      expect(log.updates.last, const Duration(seconds: 100));
      _expectHighlight(tester, 2);

      await drag.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('片尾'), findsOneWidget);
      checkClearance();
      await tester.pumpAndSettle();
      expect(log.ends, 1);
      expect(log.cancels, 0);
      expect(log.taps, 0);
      expect(find.byType(Text), findsNothing);
      expect(tester.getRect(scrubber), hitBox);
      expect(tester.getRect(progress), track);
    });
  }

  testWidgets('tap forwards to controls without starting a seek', (
    tester,
  ) async {
    final log = await _mount(tester, _phone);
    await tester.tapAt(_at(_phone, .7));
    await tester.pumpAndSettle();
    expect(log.taps, 1);
    expect(log.starts, isEmpty);
    expect(log.updates, isEmpty);
    expect(log.ends, 0);
    expect(log.cancels, 0);
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('cancel clears titles immediately with animations disabled', (
    tester,
  ) async {
    final log = await _mount(tester, _phone, disableAnimations: true);
    final drag = await tester.startGesture(_at(_phone, .55));
    await drag.moveTo(_at(_phone, .8));
    await tester.pump();
    _expectHighlight(tester, 2);
    await drag.cancel();
    await tester.pump();
    expect(find.byType(Text), findsNothing);
    expect(log.cancels, 1);
    expect(log.ends, 0);
    expect(log.taps, 0);
  });
}
