import 'package:PiliPlus/pages/live_room/widgets/danmaku_bar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [216.0, 320.0, 402.0, 466.0, 669.0, 1032.0]) {
    for (final inset in [0.0, 34.0]) {
      testWidgets('composer bounds and taps at $width with inset $inset', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(Size(width, 700));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var taps = 0;
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: LiveDanmakuBar(
                bottomInset: inset,
                indicator: const SizedBox(height: 2),
                builder: (_, compact) => GestureDetector(
                  key: const ValueKey('controls'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps++,
                  child: Center(
                    child: Row(
                      spacing: compact ? 4 : 6,
                      children: [
                        for (var i = 0; i < 3; i++)
                          SizedBox.square(dimension: compact ? 34 : 44),
                        SizedBox(width: compact ? 48 : 80, height: 22),
                        const Expanded(
                          child: Text(
                            '发送弹幕',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final surface = tester.getRect(find.byType(DecoratedBox));
        expect(surface.width, lessThanOrEqualTo(420));
        expect(surface.height, 56);
        expect(surface.center.dx, closeTo(width / 2, 0.01));
        expect(surface.left, greaterThanOrEqualTo(12));
        expect(surface.bottom, 700 - (inset > 8 ? inset : 8));
        expect(
          tester.getSize(find.byType(LiveDanmakuBar)).height,
          LiveDanmakuBar.heightFor(inset),
        );
        await tester.tap(find.byKey(const ValueKey('controls')));
        expect(taps, 1);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
