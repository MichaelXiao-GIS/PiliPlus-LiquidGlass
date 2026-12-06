import 'dart:io';

import 'package:PiliPlus/common/widgets/liquid_glass/glass_scroll_chrome.dart';
import 'package:PiliPlus/common/widgets/pair.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/live/live_feed_index/card_data_list_item.dart';
import 'package:PiliPlus/models_new/live/live_feed_index/card_list.dart';
import 'package:PiliPlus/models_new/live/live_second_list/tag.dart';
import 'package:PiliPlus/pages/live/controller.dart';
import 'package:PiliPlus/pages/live/view.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

// Keep the production page, scroll controller and category actions; replace
// network responses only. Null image URLs use the normal offline placeholders.
class _LiveController extends LiveController {
  _LiveController({required bool follows, this.countForTest = 40}) {
    topState.value = Pair(
      first: follows
          ? LiveCardList.fromJson({
              'card_data': {
                'my_idol_v1': {
                  'extra_info': {'total_count': 2},
                  'list': [
                    {'roomid': 1, 'uname': '关注主播甲'},
                    {'roomid': 2, 'uname': '关注主播乙'},
                  ],
                },
              },
            })
          : null,
      second: LiveCardList.kAreaEntrance,
    );
    queryData();
  }

  final int countForTest;
  int refreshes = 0;

  // The fixture has no account service or network subscriptions.
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> queryTop() async {}

  @override
  Future<void> onLoadMore() async {}

  @override
  Future<void> onRefresh() {
    refreshes++;
    return super.onRefresh();
  }

  @override
  Future<void> queryData([bool isRefresh = true]) async {
    newTags = areaIndex.value == 0
        ? null
        : [
            LiveSecondTag(name: '综合', sortType: 'hot'),
            LiveSecondTag(name: '最新', sortType: 'new'),
          ];
    loadingState.value = Success(
      List.generate(
        countForTest,
        (i) => CardLiveItem(
          roomid: i + 100,
          title: '直播推荐 $i',
          uname: '推荐主播 $i',
          areaName: '直播分类',
        ),
      ),
    );
  }
}

void main() {
  late Directory temp;
  setUpAll(() async {
    temp = await Directory.systemTemp.createTemp('piliplus-live-fixed-');
    Hive.init(temp.path);
    GStorage.setting = await Hive.openBox('setting');
  });
  tearDownAll(() async {
    await Hive.close();
    await temp.delete(recursive: true);
  });
  tearDown(Get.reset);

  Future<void> pumpPage(
    WidgetTester tester,
    Size size,
    _LiveController controller,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Get.put<LiveController>(controller);
    final chrome = GlassScrollController();
    addTearDown(chrome.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: GlassScrollScope(
            controller: chrome,
            child: const GlassScrollPage(
              header: Center(child: Text('首页导航')),
              headerExtent: 120,
              body: GlassScrollBody(child: LivePage()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final feed = find.byWidgetPredicate(
    (w) => w is CustomScrollView && w.scrollDirection == Axis.vertical,
  );
  for (final size in [
    const Size(402, 874), // iPhone
    const Size(669, 951), // Duo portrait
    const Size(951, 669), // Duo landscape
    const Size(1032, 1376), // iPad portrait
    const Size(1376, 1032), // iPad landscape
  ]) {
    for (final follows in [false, true]) {
      testWidgets(
        'live controls stay clear and usable while feed scrolls: $size/$follows',
        (tester) async {
          final controller = _LiveController(follows: follows);
          await pumpPage(tester, size, controller);
          final category = find.text('人气');
          final before = tester.getRect(category);
          final avatarBefore = follows
              ? tester.getRect(find.text('关注主播甲'))
              : null;
          expect(before.top, greaterThanOrEqualTo(148));
          await tester.drag(feed, const Offset(0, -400));
          await tester.pumpAndSettle();
          expect(controller.scrollController.offset, greaterThan(100));
          expect(tester.getRect(category), before);
          if (follows) {
            expect(tester.getRect(find.text('关注主播甲')), avatarBefore);
          }
          await tester.drag(feed, const Offset(0, 160));
          await tester.pumpAndSettle();
          expect(tester.getRect(category), before);

          await tester.tap(category);
          await tester.pumpAndSettle();
          expect(controller.areaIndex.value, 1);
          expect(controller.scrollController.offset, 0);
          final sortBefore = tester.getRect(find.text('最新'));
          await tester.drag(feed, const Offset(0, -350));
          await tester.pumpAndSettle();
          expect(tester.getRect(category), before);
          expect(tester.getRect(find.text('最新')), sortBefore);
          await tester.tap(find.text('最新'));
          await tester.pumpAndSettle();
          expect(controller.sortType, 'new');
          expect(controller.scrollController.offset, 0);

          // Pull-to-refresh only moves recommendations, not the controls.
          await tester.timedDrag(
            feed,
            const Offset(0, 400),
            const Duration(milliseconds: 700),
          );
          await tester.pumpAndSettle();
          expect(controller.refreshes, greaterThan(0));
          expect(tester.getRect(category), before);
          expect(tester.takeException(), isNull);
        },
        variant: const TargetPlatformVariant({TargetPlatform.iOS}),
      );
    }
  }

  testWidgets(
    'short live feed still refreshes without moving followed streamers',
    (tester) async {
      final controller = _LiveController(follows: true, countForTest: 1);
      await pumpPage(tester, const Size(402, 874), controller);
      final before = tester.getRect(find.text('关注主播甲'));
      await tester.timedDrag(
        feed,
        const Offset(0, 400),
        const Duration(milliseconds: 700),
      );
      await tester.pumpAndSettle();
      expect(controller.refreshes, 1);
      expect(tester.getRect(find.text('关注主播甲')), before);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );
}
