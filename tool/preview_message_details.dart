// Offline simulator fixture using the real message pages and controllers.
// flutter run -t tool/preview_message_details.dart
// Only this entrypoint replaces API responses. It is not used by the IPA.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:PiliPlus/common/widgets/flutter/chat_list_view.dart';
import 'package:PiliPlus/common/widgets/flutter/text_field/editable_text.dart'
    show EditableText, EditableTextState;
import 'package:PiliPlus/common/widgets/liquid_glass/glass_platform.dart';
import 'package:PiliPlus/grpc/bilibili/app/im/v1.pb.dart' as im;
import 'package:PiliPlus/grpc/bilibili/im/interfaces/v1.pb.dart';
import 'package:PiliPlus/grpc/bilibili/im/type.pb.dart';
import 'package:PiliPlus/grpc/grpc_req.dart';
import 'package:PiliPlus/grpc/url.dart';
import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/pages/msg_feed_top/like_detail/view.dart';
import 'package:PiliPlus/pages/whisper_detail/view.dart';
import 'package:PiliPlus/pages/whisper_detail/widget/chat_item.dart';
import 'package:PiliPlus/pages/whisper_secondary/view.dart';
import 'package:PiliPlus/utils/cache_manager.dart';
import 'package:PiliPlus/utils/image_utils.dart';
import 'package:PiliPlus/utils/ios/ios_theme.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:dio/dio.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart'
    hide EditableText, EditableTextState;
import 'package:path_provider/path_provider.dart';
import 'package:protobuf/protobuf.dart';

String _kind = 'official';
late String _avatar;
final _errors = <String>[];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tmpDirPath = (await getTemporaryDirectory()).path;
  appSupportDirPath =
      '${(await getApplicationSupportDirectory()).path}/header-qa';
  await GStorage.init();
  await CacheManager.ensureInitialized();
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  _avatar = 'http://127.0.0.1:${server.port}/avatar.png';
  await File('$appSupportDirPath/qa-port.txt').writeAsString('${server.port}');
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..drawColor(const Color(0xFF32AABF), BlendMode.src)
    ..drawCircle(const Offset(32, 24), 11, Paint()..color = Colors.white)
    ..drawOval(
      const Rect.fromLTWH(10, 38, 44, 32),
      Paint()..color = Colors.white,
    );
  final picture = recorder.endRecording();
  final avatar = await picture.toImage(64, 64);
  final bytes = (await avatar.toByteData(format: ui.ImageByteFormat.png))!
      .buffer
      .asUint8List();
  final avatarFile = await CacheManager.manager.putFile(
    ImageUtils.thumbnailUrl(_avatar),
    bytes,
    fileExtension: 'png',
  );
  // This cache version reads key + extension, while putFile inserts a dot.
  // Seed the exact on-disk path used by the image loader for offline fixtures.
  await avatarFile.rename(
    avatarFile.path.replaceFirst(RegExp(r'\.png$'), 'png'),
  );
  avatar.dispose();
  picture.dispose();
  Request();
  Request.dio.interceptors
    ..clear()
    ..add(InterceptorsWrapper(onRequest: _respond));
  final presentError = FlutterError.onError;
  FlutterError.onError = (details) {
    _errors.add(details.exceptionAsString());
    presentError?.call(details);
  };
  server.listen((request) async {
    try {
      if (request.uri.path.startsWith('/avatar.png')) {
        request.response.headers.contentType = ContentType('image', 'png');
        request.response.add(bytes);
      } else {
        final query = request.uri.queryParameters;
        switch (request.uri.path) {
          case '/route':
            _open(query['kind'] ?? 'official');
          case '/scroll':
            final position = _scrollable()?.position;
            if (position != null) {
              final target = switch (query['to']) {
                'oldest' => position.maxScrollExtent,
                'latest' => position.minScrollExtent,
                _ => position.pixels + double.parse(query['delta'] ?? '100'),
              };
              await position.animateTo(
                target.clamp(
                  position.minScrollExtent,
                  position.maxScrollExtent,
                ),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeInOut,
              );
            }
          case '/focus':
            for (final element in _elements()) {
              if (element.widget case EditableText(
                :final focusNode,
                :final controller,
              )) {
                focusNode.requestFocus();
                const text = '测试输入：文字和输入框应完整可见';
                if (element is StatefulElement &&
                    element.state is EditableTextState) {
                  controller.clear();
                  (element.state as EditableTextState)
                      .updateEditingValueWithDeltas([
                        const TextEditingDeltaInsertion(
                          oldText: '',
                          textInserted: text,
                          insertionOffset: 0,
                          selection: TextSelection.collapsed(
                            offset: text.length,
                          ),
                          composing: TextRange.empty,
                        ),
                      ]);
                }
                break;
              }
            }
          case '/unfocus':
            FocusManager.instance.primaryFocus?.unfocus();
          case '/theme':
            Get.changeThemeMode(
              query['dark'] == '1' ? ThemeMode.dark : ThemeMode.light,
            );
          case '/back':
            Get.back();
        }
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(_state()));
      }
    } catch (error, stack) {
      _errors.add('$error\n$stack');
      request.response.statusCode = 500;
      request.response.write('$error');
    }
    await request.response.close();
  });
  runApp(
    GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: IosTheme.apply(ThemeData()),
      darkTheme: IosTheme.apply(ThemeData(brightness: Brightness.dark)),
      themeMode: ThemeMode.light,
      locale: const Locale('zh', 'CN'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: FlutterSmartDialog.init(
        builder: (_, child) => GlassPlatformScope(child: child!),
      ),
      getPages: [
        GetPage(
          name: '/',
          page: () => Scaffold(
            appBar: AppBar(title: const Text('消息顶栏验证 · 本地数据')),
            body: ListView(
              children: [
                for (final kind in [
                  'official',
                  'official-short',
                  'private',
                  'private-short',
                  'groups',
                  'likes',
                ])
                  ListTile(title: Text(kind), onTap: () => _open(kind)),
              ],
            ),
          ),
        ),
        GetPage(name: '/conversation', page: () => const WhisperDetailPage()),
        GetPage(
          name: '/groups',
          page: () => const WhisperSecPage(
            name: '我的应援团',
            sessionPageType: im.SessionPageType.SESSION_PAGE_TYPE_GROUP,
          ),
        ),
        GetPage(name: '/likes', page: () => const LikeDetailPage()),
      ],
    ),
  );
}

void _open(String kind) {
  _kind = kind;
  Get.until((route) => route.isFirst);
  if (kind == 'groups') {
    Get.toNamed('/groups');
  } else if (kind == 'likes') {
    Get.toNamed('/likes', arguments: {'id': 'qa', 'counts': 24});
  } else {
    Get.toNamed(
      '/conversation',
      arguments: {
        'talkerId': 42,
        'name': kind.startsWith('private') ? '私信测试' : '创作助手',
        'face': _avatar,
        if (kind.startsWith('private')) 'mid': 42,
      },
    );
  }
}

void _respond(RequestOptions options, RequestInterceptorHandler handler) {
  GeneratedMessage? proto;
  Object json = {'code': 0, 'data': <String, Object>{}};
  if (options.path.endsWith(GrpcUrl.syncFetchSessionMsgs)) {
    proto = RspSessionMsg(
      hasMore: 0,
      messages: List.generate(
        _kind.endsWith('short') ? 2 : 24,
        (i) => Msg(
          senderUid: Int64(i.isEven ? 42 : 0),
          receiverId: Int64(42),
          msgSeqno: Int64(24 - i),
          msgKey: Int64(24 - i),
          timestamp: Int64(1796464800 - i * 3600),
          msgType: _kind.startsWith('private') ? 1 : 10,
          content: jsonEncode(
            _kind.startsWith('private')
                ? {
                    'content':
                        '消息 ${24 - i}：这是用于验证顶栏的本地测试内容。滚动时正文逐渐模糊，标题和返回按钮保持清晰。',
                  }
                : {
                    'title': '通知 ${24 - i} · 创作进度提醒',
                    'text': '这是一条本地测试通知。首条内容应完整可见，滚动时从半透明顶栏后方经过。',
                    'modules': [
                      {'title': '截止时间', 'detail': '2026 年 12 月 07 日'},
                    ],
                  },
          ),
        ),
      ),
    );
  } else if (options.path.endsWith(GrpcUrl.sessionSecondary)) {
    proto = im.SessionSecondaryReply(
      sessions: List.generate(
        24,
        (i) => im.Session()
          ..mergeFromProto3Json({
            'id': {
              'privateId': {'talkerUid': '${42 + i}'},
            },
            'sessionInfo': {
              'sessionName': '测试应援团 ${i + 1}',
              'avatar': {
                'fallbackLayers': {
                  'layers': [
                    {
                      'resource': {
                        'resImage': {
                          'imageSrc': {
                            'remote': {'url': _avatar},
                          },
                        },
                      },
                    },
                  ],
                },
              },
            },
            'msgSummary': {'rawMsg': '成员：这是用于验证滚动的本地消息'},
            'timestamp': '${(1796464800 - i * 3600) * 1000000}',
          }),
      ),
    );
  } else if (options.path == Api.msgLikeDetail) {
    json = {
      'code': 0,
      'data': {
        'items': List.generate(
          24,
          (i) => {
            'user': {
              'mid': i + 42,
              'nickname': '测试用户 ${i + 1}',
              'avatar': _avatar,
            },
            'like_time': 1796464800 - i * 3600,
          },
        ),
      },
    };
  }
  handler.resolve(
    proto == null
        ? Response(requestOptions: options, statusCode: 200, data: json)
        : Response<Uint8List>(
            requestOptions: options,
            statusCode: 200,
            headers: Headers.fromMap({
              'grpc-status': ['0'],
            }),
            data: GrpcReq.compressProtobuf(proto.writeToBuffer()),
          ),
  );
}

Iterable<Element> _elements() sync* {
  final result = <Element>[];
  void visit(Element element) {
    if (element.widget is Offstage && (element.widget as Offstage).offstage) {
      return;
    }
    result.add(element);
    element.visitChildren(visit);
  }

  final root = WidgetsBinding.instance.rootElement;
  if (root != null) visit(root);
  yield* result;
}

ScrollableState? _scrollable() {
  for (final element in _elements().toList().reversed) {
    if (element.findAncestorWidgetOfExactType<EditableText>() != null) continue;
    if (element is StatefulElement && element.state is ScrollableState) {
      final state = element.state as ScrollableState;
      if (state.position.axis == Axis.vertical) return state;
    }
  }
  return null;
}

Map<String, Object?> _state() {
  final widgets = <Map<String, Object?>>[];
  for (final element in _elements()) {
    final widget = element.widget;
    if (widget is! AppBar &&
        widget is! ChatListView &&
        widget is! ChatItem &&
        widget is! EditableText) {
      continue;
    }
    final box = element.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) continue;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    widgets.add({
      'type': '${widget.runtimeType}',
      'rect': [rect.left, rect.top, rect.width, rect.height],
      if (widget is ChatItem) 'seq': '${widget.item.msgSeqno}',
      if (widget is EditableText) ...{
        'focus': widget.focusNode.hasFocus,
        'text': widget.controller.text,
      },
    });
  }
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  final position = _scrollable()?.position;
  return {
    'route': Get.currentRoute,
    'kind': _kind,
    'size': [
      view.physicalSize.width / view.devicePixelRatio,
      view.physicalSize.height / view.devicePixelRatio,
    ],
    'keyboard': view.viewInsets.bottom / view.devicePixelRatio,
    'offset': position?.pixels,
    'max': position?.maxScrollExtent,
    'widgets': widgets,
    'errors': _errors,
  };
}
