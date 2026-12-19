// Tap to toggle controls. Long press the picture to switch between one and two burned-in subtitle lines.
// Offline chapter preview. Tap the list button, or pass
// --dart-define=OPEN_CHAPTERS_AFTER=10 to open it after ten seconds.
import 'dart:async';

import 'package:PiliPlus/common/widgets/liquid_glass/glass_platform.dart';
import 'package:PiliPlus/common/widgets/progress_bar/audio_video_progress_bar.dart';
import 'package:PiliPlus/common/widgets/progress_bar/segment_progress_bar.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/pages/video/view_point/glass_chapter_panel.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/view/view.dart' show buildChapterBar;
import 'package:PiliPlus/plugin/pl_player/widgets/bottom_control.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/glass_chapter_bar.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/glass_player_controls.dart';
import 'package:PiliPlus/utils/feed_back.dart' as feedback;
import 'package:PiliPlus/utils/ios/ios_theme.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

const _titles = [
  '适配维度说明',
  '微信、QQ',
  'B站、抖音、红书、虎扑',
  'QQ音乐、王者',
  '高德、百度地图、支付宝',
  '淘宝、京东、pdd',
  '总结',
];
const _seconds = [0, 44, 252, 643, 827, 1133, 1390, 1460];
final _segments = [
  for (var i = 0; i < _titles.length; i++)
    ViewPointSegment(
      title: _titles[i],
      from: _seconds[i],
      to: _seconds[i + 1],
      end: _seconds[i + 1] / _seconds.last,
    ),
];

// The offline preview drives seek state with a simple horizontal gesture.
// The glass dock, progress bars and chapter scrubber use the player widgets.
class _Player implements PlPlayerController {
  @override
  final showControls = false.obs;
  @override
  final buffered = 375.obs;
  @override
  final duration = _seconds.last.obs;
  @override
  bool get enableBlock => false;
  @override
  bool get showSeekPreview => false;
  @override
  bool get isFileSource => true;
  @override
  bool get showViewPoints => true;
  @override
  bool get showDmChart => true;
  @override
  double? hoverDx;
  @override
  final position = 365.obs;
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
  Future<void> seekTo(Duration position) async =>
      this.position.value = position.inSeconds;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Video implements VideoDetailController {
  @override
  final _Player plPlayerController = _Player();
  @override
  final viewPointList = <ViewPointSegment>[].obs;
  @override
  final showVP = true.obs;
  @override
  final showDmTrendChart = false.obs;
  @override
  final dmTrend = Rx<LoadingState<List<double>>?>(null);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  feedback.enableFeedback = false;
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
  ]);
  runApp(
    GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: IosTheme.apply(ThemeData.dark()),
      locale: const Locale('zh', 'CN'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (_, child) => GlassPlatformScope(child: child!),
      home: const _Preview(),
    ),
  );
}

class _Preview extends StatefulWidget {
  const _Preview();

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview>
    with SingleTickerProviderStateMixin {
  final video = _Video()..viewPointList.assignAll(_segments);
  _Player get player => video.plPlayerController;
  late final animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  double seekTarget = 0;

  bool twoLines = const bool.fromEnvironment('DOUBLE_SUBTITLES');

  Timer? timer;

  int get current => ViewPointSegment.indexAt(_segments, player.position.value);

  @override
  void initState() {
    super.initState();
    const delay = int.fromEnvironment('OPEN_CHAPTERS_AFTER', defaultValue: -1);
    if (delay > 0) timer = Timer(const Duration(seconds: delay), openPanel);
  }

  @override
  void dispose() {
    timer?.cancel();
    animation.dispose();
    super.dispose();
  }

  void seek(Duration time) => player.seekTo(time);

  void commitSeek() {
    seek(Duration(seconds: player.seekPosition.value));
    player.onSeekEnd();
  }

  void toggleControls() {
    player.showControls.toggle();
    if (player.showControls.value) {
      animation.forward();
    } else {
      animation.reverse();
    }
  }

  void openPanel() {
    timer?.cancel();
    PageUtils.showVideoBottomSheet(
      context,
      child: const SizedBox.shrink(),
      landscapeBuilder: (context) => StatefulBuilder(
        builder: (context, updatePanel) => GlassChapterPanel(
          segments: _segments,
          currentIndex: current,
          showProgress: video.showVP.value,
          onShowProgressChanged: (value) {
            video.showVP.value = value;
            updatePanel(() {});
          },
          onSeek: (time) {
            Navigator.of(context).pop();
            seek(time);
          },
          onClose: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: toggleControls,
          onLongPress: () => setState(() => twoLines = !twoLines),
          onHorizontalDragStart: (_) {
            seekTarget = player.position.value.toDouble();
            player.onSeekStart(seekTarget.round());
          },
          onHorizontalDragUpdate: (event) {
            seekTarget =
                (seekTarget +
                        event.delta.dx /
                            MediaQuery.sizeOf(context).width *
                            _seconds.last)
                    .clamp(0.0, _seconds.last.toDouble());
            player.seekPosition.value = seekTarget.round();
          },
          onHorizontalDragCancel: player.onSeekEnd,
          onHorizontalDragEnd: (_) => commitSeek(),
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 1920,
              height: 1080,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      Color(0xff8fbebb),
                      Color(0xff364f78),
                      Color(0xff101420),
                    ],
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: const Alignment(-.8, 0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '折叠屏应用适配体验',
                            style: TextStyle(fontSize: 72),
                          ),
                          const SizedBox(height: 28),
                          Obx(
                            () => Text(
                              _titles[current],
                              style: const TextStyle(fontSize: 46),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      bottom: 1080 * .04,
                      child: _Subtitle(twoLines: twoLines),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: GlassChapterBar.edgeBottom,
          child: Obx(() {
            if (player.showControls.value) return const SizedBox.shrink();
            final chapterEnds = video.showVP.value
                ? GlassChapterBar.dividers(video.viewPointList)
                : const <double>[];

            return Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Obx(
                  () => ProgressBar(
                    progress: player.progress,
                    total: _seconds.last,
                    buffered: player.buffered.value,
                    barHeight: 3.5,
                    chapterEnds: chapterEnds,
                    thumbRadius: 2.5,
                    progressBarColor: const Color(0xfffb7299),
                    thumbColor: const Color(0xfffb7299),
                    thumbGlowColor: Colors.transparent,
                    baseBarColor: const Color(0x33ffffff),
                    bufferedBarColor: Colors.white38,
                  ),
                ),
                if (video.showVP.value) ...[
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: GlassChapterBar.trackOffset,
                    ),
                    child: buildChapterBar(
                      video,
                      glass: true,
                      edgeToEdge: true,
                      onSeek: null,
                      showTitles: player.isSeeking.value,
                    ),
                  ),
                  GlassChapterScrubber(
                    duration: Duration(seconds: _seconds.last),
                    onStart: (target) => player.onSeekStart(target.inSeconds),
                    onUpdate: (target) =>
                        player.seekPosition.value = target.inSeconds,
                    onEnd: commitSeek,
                    onCancel: player.onSeekEnd,
                    onTap: toggleControls,
                  ),
                ],
              ],
            );
          }),
        ),
        GlassPlayerChrome(
          animation: animation,
          header: Align(
            heightFactor: 1,
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: '章节',
              onPressed: openPanel,
              icon: const Icon(Icons.playlist_play),
            ),
          ),
          footer: BottomControl(
            maxWidth: MediaQuery.sizeOf(context).width,
            glassChapters: true,
            animCtr: animation,
            controller: player,
            videoDetailController: video,
            buildBottomControl: () => SizedBox(
              height: 44,
              child: Row(
                children: [
                  const Icon(Icons.pause),
                  const SizedBox(width: 12),
                  Obx(() => Text(_titles[current])),
                  const Spacer(),
                  IconButton(
                    onPressed: openPanel,
                    icon: const Icon(Icons.playlist_play),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Subtitle extends StatelessWidget {
  const _Subtitle({required this.twoLines});

  final bool twoLines;

  @override
  Widget build(BuildContext context) {
    const line = '展开屏幕后，视频两侧的黑边变窄了';
    final caption = twoLines ? '我们再来看一下横屏播放的效果\n$line' : line;
    const style = TextStyle(
      fontSize: 52,
      fontWeight: FontWeight.w600,
      height: 1.25,
    );
    return Stack(
      children: [
        for (final stroke in [true, false])
          Text(
            caption,
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
            style: stroke
                ? style.copyWith(
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeJoin = StrokeJoin.round
                      ..strokeWidth = 7
                      ..color = Colors.black,
                  )
                : style.copyWith(color: Colors.white),
          ),
      ],
    );
  }
}
