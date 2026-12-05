import 'package:PiliPlus/common/widgets/flutter/chat_list_view.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_page_bar.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _composerKey = ValueKey('composer');
const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

Future<void> _pumpConversation(
  WidgetTester tester, {
  required ScrollController controller,
  required int count,
  Size size = const Size(402, 874),
  EdgeInsets safe = const EdgeInsets.fromLTRB(0, 62, 0, 34),
  double composerHeight = 56,
  VoidCallback? onSettings,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: size, padding: safe, viewPadding: safe),
        child: Builder(
          builder: (context) => SimpleScaffold(
            overlayAppBar: true,
            appBar: AppBar(
              title: const Text('会话详情'),
              actions: [
                IconButton(
                  tooltip: '设置',
                  onPressed: onSettings ?? () {},
                  icon: const Icon(Icons.settings),
                ),
              ],
            ),
            body: Padding(
              padding: EdgeInsets.only(left: safe.left, right: safe.right),
              child: Column(
                children: [
                  Expanded(
                    child: ChatListView.separated(
                      maxExtent: 625,
                      controller: controller,
                      padding: EdgeInsets.fromLTRB(
                        kChatListPadding,
                        kChatListPadding + GlassPageBar.topInset(context),
                        kChatListPadding,
                        kChatListPadding,
                      ),
                      itemCount: count,
                      itemBuilder: (_, index) => SizedBox(
                        key: ValueKey(index),
                        height: 42,
                        child: Text('消息 $index'),
                      ),
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                    ),
                  ),
                  SizedBox(key: _composerKey, height: composerHeight),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectOldestBelowToolbar(WidgetTester tester, int count) {
  final oldest = tester.getRect(find.byKey(ValueKey(count - 1)));
  final toolbarBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
  expect(oldest.top, greaterThanOrEqualTo(toolbarBottom + kChatListPadding));
  expect(oldest.top - toolbarBottom, lessThan(kChatListPadding + 16));
}

void main() {
  testWidgets(
    'short chats stay below the overlay after rotation and composer resize',
    (tester) async {
      addTearDown(tester.view.reset);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _pumpConversation(tester, controller: controller, count: 2);
      _expectOldestBelowToolbar(tester, 2);
      expect(controller.offset, 0);

      // Reuse the same render objects as the safe area and toolbar inset change.
      await _pumpConversation(
        tester,
        controller: controller,
        count: 2,
        size: const Size(874, 402),
        safe: const EdgeInsets.fromLTRB(62, 0, 0, 21),
        composerHeight: 96,
      );
      _expectOldestBelowToolbar(tester, 2);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey(1))).dx,
        greaterThanOrEqualTo(62 + kChatListPadding),
      );
      expect(
        tester.getBottomLeft(find.byKey(const ValueKey(0))).dy,
        lessThan(tester.getTopLeft(find.byKey(_composerKey)).dy),
      );

      // A keyboard/panel reduces the viewport, but cannot cover the messages.
      await _pumpConversation(
        tester,
        controller: controller,
        count: 2,
        composerHeight: 350,
      );
      _expectOldestBelowToolbar(tester, 2);
      expect(controller.offset, 0);

      // Official conversations have no composer; tablets keep the centered
      // reading column while the glass spans the whole window.
      await _pumpConversation(
        tester,
        controller: controller,
        count: 2,
        size: const Size(1376, 1032),
        safe: const EdgeInsets.fromLTRB(0, 24, 0, 20),
        composerHeight: 20,
      );
      _expectOldestBelowToolbar(tester, 2);
      expect(tester.getSize(find.byKey(const ValueKey(1))).width, 625);
      expect(tester.takeException(), isNull);
    },
    variant: _platforms,
  );

  testWidgets(
    'long chats reveal the oldest message and scroll behind tappable controls',
    (tester) async {
      addTearDown(tester.view.reset);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      var settingsTaps = 0;
      await _pumpConversation(
        tester,
        controller: controller,
        count: 40,
        onSettings: () => settingsTaps++,
      );
      final viewport = tester.getRect(find.byType(ChatListView));
      final composer = tester.getRect(find.byKey(_composerKey));
      final button = tester.getRect(find.byTooltip('设置'));
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      expect(
        viewport.top,
        ios ? 0 : tester.getBottomLeft(find.byType(AppBar)).dy,
      );
      expect(viewport.bottom, composer.top);
      expect(
        tester.getBottomLeft(find.byKey(const ValueKey(0))).dy,
        closeTo(composer.top - kChatListPadding, 0.01),
      );

      // Extents become exact once the lazy list has laid out its history end.
      for (var i = 0; i < 3; i++) {
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pump();
      }
      _expectOldestBelowToolbar(tester, 40);
      final oldest = tester.getRect(find.byKey(const ValueKey(39)));
      controller.jumpTo(
        controller.offset - (oldest.center.dy - button.center.dy),
      );
      await tester.pump();
      expect(tester.getRect(find.byTooltip('设置')), button);
      expect(tester.getRect(find.byKey(_composerKey)), composer);
      if (ios) {
        final row = tester.getRect(find.byKey(const ValueKey(39)));
        expect(row.top, lessThan(button.center.dy));
        expect(row.bottom, greaterThan(button.center.dy));
        expect(viewport.top, lessThan(row.top));
      }
      await tester.tap(find.byTooltip('设置'));
      expect(settingsTaps, 1);
      expect(tester.takeException(), isNull);
    },
    variant: _platforms,
  );
}
