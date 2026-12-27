import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:PiliPlus/pages/video/widgets/inline_player_menu.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _panel = find.byKey(const ValueKey('inline-player-panel'));
final _list = find.byKey(const ValueKey('inline-player-list'));
const _outer = Size(466, 678);
const _side = EdgeInsets.only(right: 84, bottom: 34);
DisplayFeature _cutout(Rect bounds) => DisplayFeature(
  bounds: bounds,
  type: DisplayFeatureType.cutout,
  state: DisplayFeatureState.unknown,
);

Future<void> _open(
  WidgetTester tester,
  Size size, {
  EdgeInsets safe = EdgeInsets.zero,
  bool camera = false,
  double scale = 1,
  bool actions = true,
  VoidCallback? onTap,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final data = MediaQueryData(
    size: size,
    padding: safe,
    viewPadding: safe,
    displayFeatures: camera
        ? [
            _cutout(Rect.fromLTWH(safe.left > 0 ? 29 : 399, 29, 37, 37)),
            _cutout(Rect.fromLTWH(safe.left > 0 ? 0 : 382, 0, 84, 174)),
          ]
        : const [],
    textScaler: TextScaler.linear(scale),
  );
  await tester.pumpWidget(
    MaterialApp(
      builder: (_, child) => MediaQuery(data: data, child: child!),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showInlinePlayerMenu(
                context,
                child: InlinePlayerMenu(
                  actions: [
                    if (actions)
                      for (final label in ['稍后再看', '查看笔记', '离线缓存', '保存封面'])
                        InlinePlayerAction(
                          icon: Icons.watch_later_outlined,
                          label: label,
                          onTap: onTap ?? () {},
                        ),
                  ],
                  children: [
                    const ListTile(dense: true, title: Text('播放速度')),
                    const InlinePlayerMenuHeading('画面与音质'),
                    for (final label in [
                      '画面比例',
                      '画质',
                      '音质',
                      '音频设置',
                      '弹幕设置',
                      '字幕设置',
                      '定时关闭',
                      '播放信息',
                      '播放设置',
                      '反馈',
                      '举报',
                    ])
                      ListTile(dense: true, title: Text(label), onTap: () {}),
                  ],
                ),
              ),
              child: const Text('更多'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('更多'));
  await tester.pumpAndSettle();
  expect(find.text('播放选项'), findsOneWidget);
  expect(tester.takeException(), isNull);
}

void _expectPlayerClearance(Rect panel, Size size, EdgeInsets safe) {
  final playerBottom = safe.top + size.width * 9 / 16;
  expect(panel.top - playerBottom, greaterThanOrEqualTo(16));
  expect(size.height - safe.bottom - panel.bottom, closeTo(12, .01));
}

void main() {
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  for (final (size, safe, camera, bottom) in [
    (const Size(320, 568), EdgeInsets.zero, false, true),
    (
      const Size(402, 874),
      const EdgeInsets.only(top: 59, bottom: 34),
      false,
      true,
    ),
    (
      const Size(402, 874),
      const EdgeInsets.only(top: 62, bottom: 34),
      false,
      true,
    ),
    (_outer, const EdgeInsets.only(bottom: 34), false, true),
    (_outer, _side, true, true),
    (_outer, const EdgeInsets.only(left: 84, bottom: 34), true, true),
    (const Size(678, 466), _side, false, false),
    (const Size(626, 890), EdgeInsets.zero, false, false),
    (const Size(951, 669), _side, false, false),
    (
      const Size(834, 1194),
      const EdgeInsets.only(top: 24, bottom: 20),
      false,
      false,
    ),
  ]) {
    for (final scale in [1.0, 2.5]) {
      testWidgets('inline player menu at $size / $safe / ${scale}x', (
        tester,
      ) async {
        await _open(tester, size, safe: safe, camera: camera, scale: scale);
        final panel = tester.getRect(_panel);
        expect(panel.bottom - tester.getRect(_list).bottom, closeTo(14, .01));
        final usable = safe.deflateRect(Offset.zero & size);
        expect(panel.top, greaterThanOrEqualTo(usable.top));
        expect(panel.bottom, lessThanOrEqualTo(usable.bottom));
        expect(panel.left, greaterThanOrEqualTo(camera ? 0.0 : usable.left));
        expect(
          panel.right,
          lessThanOrEqualTo(camera ? size.width : usable.right),
        );
        if (bottom) {
          expect(panel.center.dx, closeTo(size.width / 2, 0.5));
          _expectPlayerClearance(panel, size, safe);
          expect(find.text('稍后再看').hitTestable(), findsOneWidget);
          if (camera) {
            expect(panel.left, closeTo(12, .5));
          }
        } else {
          expect(usable.right - panel.right, lessThan(32));
          expect(panel.center.dy, closeTo(usable.center.dy, 1));
        }
        await tester.scrollUntilVisible(
          find.text('举报'),
          100,
          scrollable: find.descendant(
            of: _list,
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('举报').hitTestable(), findsOneWidget);
        await tester.tap(find.byTooltip('关闭播放选项'));
        await tester.pumpAndSettle();
        expect(_panel, findsNothing);
        expect(tester.takeException(), isNull);
      }, variant: ios);
    }
  }

  testWidgets('open menu remeasures the player after rotation', (tester) async {
    const portrait = Size(402, 874);
    final playerKey = GlobalKey();
    var playerHeight = 298.0;
    await tester.binding.setSurfaceSize(portrait);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayoutBuilder(
            builder: (context, constraints) => Padding(
              padding: const EdgeInsets.only(top: 62),
              child: SizedBox(
                key: playerKey,
                width: constraints.maxWidth,
                height: playerHeight,
                child: TextButton(
                  onPressed: () => showInlinePlayerMenu(
                    context,
                    child: InlinePlayerMenu(
                      playerKey: playerKey,
                      actions: const [],
                      children: const [ListTile(title: Text('播放速度'))],
                    ),
                  ),
                  child: const Text('更多'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('更多'));
    await tester.pumpAndSettle();

    void checkGap(double expectedBottom) {
      final bottom = tester.getRect(find.byKey(playerKey)).bottom;
      expect(bottom, expectedBottom);
      expect(tester.getRect(_panel).top - bottom, closeTo(16, .01));
      expect(tester.takeException(), isNull);
    }

    checkGap(360);
    await tester.binding.setSurfaceSize(portrait.flipped);
    await tester.pumpAndSettle();
    expect(tester.getRect(_panel).right, closeTo(portrait.height - 16, .01));

    playerHeight = 338;
    await tester.binding.setSurfaceSize(portrait);
    await tester.pumpAndSettle();
    checkGap(400);
  }, variant: ios);

  testWidgets('unknown Duo inset is preserved and outside tap dismisses', (
    tester,
  ) async {
    await _open(tester, _outer, safe: _side);
    final panel = tester.getRect(_panel);
    _expectPlayerClearance(panel, _outer, _side);
    expect(panel.right, lessThanOrEqualTo(_outer.width - _side.right));
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
  }, variant: ios);

  testWidgets('one quick action tap invokes its callback once', (tester) async {
    var taps = 0;
    await _open(tester, _outer, onTap: () => taps++);
    await tester.tap(find.text('稍后再看'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  }, variant: ios);

  testWidgets('empty actions leave no blank row above playback settings', (
    tester,
  ) async {
    await _open(tester, _outer, actions: false);
    expect(find.text('稍后再看'), findsNothing);
    expect(find.text('画面与音质'), findsOneWidget);
    final top = tester.getTopLeft(find.widgetWithText(ListTile, '播放速度')).dy;
    expect(top - tester.getTopLeft(_list).dy, inInclusiveRange(0, 32));
  }, variant: ios);
}
