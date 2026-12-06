// Offline layout fixture: real composer surface and live-message input panel.
// flutter run -t tool/preview_live_composer.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/liquid_glass/glass_platform.dart';
import 'package:PiliPlus/pages/common/publish/publish_route.dart';
import 'package:PiliPlus/pages/live_room/controller.dart';
import 'package:PiliPlus/pages/live_room/send_danmaku/view.dart';
import 'package:PiliPlus/pages/live_room/widgets/danmaku_bar.dart';
import 'package:PiliPlus/utils/ios/ios_theme.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

final _bar = GlobalKey();
final _errors = <String>[];

// No account, media player or live network connection is created by this fixture.
class _OfflineRoom implements LiveRoomController {
  @override
  int get roomId => 1;
  @override
  bool get isMainLogin => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void _openInput() => Get.key.currentState!.push(
  PublishRoute(
    pageBuilder: (_, _, _) => LiveSendDmPanel(
      liveRoomController: _OfflineRoom(),
    ),
  ),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tmpDirPath = (await getTemporaryDirectory()).path;
  appSupportDirPath =
      '${(await getApplicationSupportDirectory()).path}/live-composer-qa';
  await GStorage.init();
  final presentError = FlutterError.onError;
  FlutterError.onError = (details) {
    _errors.add(details.exceptionAsString());
    presentError?.call(details);
  };
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  await File('$appSupportDirPath/qa-port.txt').writeAsString('${server.port}');
  server.listen((request) async {
    if (request.uri.path == '/input') _openInput();
    if (request.uri.path == '/back') Get.back();
    final context = _bar.currentContext!;
    final media = MediaQuery.of(context);
    final box = context.findRenderObject()! as RenderBox;
    request.response.headers.contentType = ContentType.json;
    request.response.write(
      jsonEncode({
        'size': [media.size.width, media.size.height],
        'safeBottom': media.viewPadding.bottom,
        'keyboard': media.viewInsets.bottom,
        'bar': [box.size.width, box.size.height],
        'errors': _errors,
      }),
    );
    await request.response.close();
  });
  runApp(
    GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: IosTheme.apply(ThemeData(brightness: Brightness.dark)),
      locale: const Locale('zh', 'CN'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: FlutterSmartDialog.init(
        builder: (_, child) => GlassPlatformScope(child: child!),
      ),
      home: const _Preview(),
    ),
  );
}

class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final portrait = media.size.height > media.size.width;
    final bottom = media.viewPadding.bottom;
    final pane = Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: 40,
            itemBuilder: (_, index) => Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Text(
                '观众 ${index + 1}：直播弹幕布局验证',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ),
        ),
        LiveDanmakuBar(
          key: _bar,
          bottomInset: bottom,
          builder: (_, compact) {
            Widget button(IconData icon) => SizedBox.square(
              dimension: compact ? 34 : 44,
              child: IconButton(
                onPressed: _openInput,
                icon: Icon(icon, size: 22),
              ),
            );
            return GestureDetector(
              onTap: _openInput,
              behavior: HitTestBehavior.opaque,
              child: Center(
                child: Row(
                  spacing: compact ? 4 : 6,
                  children: [
                    button(Icons.subtitles_outlined),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white70),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('未佩戴', style: TextStyle(fontSize: 12)),
                    ),
                    const Expanded(
                      child: Text(
                        '发送弹幕',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    button(Icons.thumb_up_off_alt),
                    button(Icons.emoji_emotions_outlined),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
    const video = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF254F78), Color(0xFF5D426C)],
        ),
      ),
      child: Center(child: Icon(Icons.live_tv, size: 64)),
    );
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: const Color(0xFF183047),
      appBar: AppBar(title: const Text('直播弹幕栏 · 本地验证')),
      body: portrait
          ? Column(
              children: [
                SizedBox(height: media.size.width * 9 / 16, child: video),
                Expanded(child: pane),
              ],
            )
          : Row(
              children: [
                const Expanded(child: video),
                SizedBox(
                  width: math.min(352, media.size.width * .45),
                  child: pane,
                ),
              ],
            ),
    );
  }
}
