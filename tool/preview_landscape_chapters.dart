// Offline chapter preview. Tap the list button, or pass
// --dart-define=OPEN_CHAPTERS_AFTER=10 to open it after ten seconds.
import 'dart:async';

import 'package:PiliPlus/common/widgets/liquid_glass/glass_platform.dart';
import 'package:PiliPlus/common/widgets/progress_bar/audio_video_progress_bar.dart';
import 'package:PiliPlus/common/widgets/progress_bar/segment_progress_bar.dart';
import 'package:PiliPlus/pages/video/view_point/glass_chapter_panel.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/glass_chapter_bar.dart';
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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

class _PreviewState extends State<_Preview> {
  int position = 365;
  bool showProgress = true;
  Timer? timer;

  int get current => ViewPointSegment.indexAt(_segments, position);

  @override
  void initState() {
    super.initState();
    const delay = int.fromEnvironment('OPEN_CHAPTERS_AFTER', defaultValue: -1);
    if (delay > 0) timer = Timer(const Duration(seconds: delay), openPanel);
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void seek(Duration time) => setState(() => position = time.inSeconds);

  void openPanel() {
    timer?.cancel();
    PageUtils.showVideoBottomSheet(
      context,
      child: const SizedBox.shrink(),
      landscapeBuilder: (context) => StatefulBuilder(
        builder: (context, updatePanel) => GlassChapterPanel(
          segments: _segments,
          currentIndex: current,
          showProgress: showProgress,
          onShowProgressChanged: (value) {
            setState(() => showProgress = value);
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
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xff8fbebb), Color(0xff364f78), Color(0xff101420)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: '章节',
                onPressed: openPanel,
                icon: const Icon(Icons.playlist_play),
              ),
            ),
          ),
          Expanded(
            child: SafeArea(
              child: Align(
                alignment: const Alignment(-.8, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('折叠屏应用适配体验', style: TextStyle(fontSize: 28)),
                    const SizedBox(height: 12),
                    Text(
                      _titles[current],
                      style: const TextStyle(fontSize: 18),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Stack(
            alignment: Alignment.bottomCenter,
            children: [
              ProgressBar(
                progress: position,
                total: _seconds.last,
                buffered: position + 10,
                barHeight: 3.5,
                thumbRadius: 2.5,
                progressBarColor: const Color(0xfffb7299),
                thumbColor: const Color(0xfffb7299),
                thumbGlowColor: Colors.transparent,
                baseBarColor: const Color(0x33ffffff),
                bufferedBarColor: Colors.white38,
              ),
              if (showProgress)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4.25),
                  child: GlassChapterBar(
                    edgeToEdge: true,
                    segments: _segments,
                    currentIndex: current,
                    onSeek: seek,
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
