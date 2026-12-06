import 'package:PiliPlus/common/widgets/liquid_glass/glass_scroll_chrome.dart';
import 'package:flutter/widgets.dart';

/// Live discovery keeps followed streamers and filters outside the feed's
/// viewport. Only recommendations scroll, including during pull-to-refresh.
class LiveFeedLayout extends StatelessWidget {
  const LiveFeedLayout({
    super.key,
    required this.header,
    required this.body,
  });

  final Widget header;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final top = GlassScrollInsets.pinnedTopOf(context);
    return Padding(
      // The home backdrop extends below its controls. Keep live controls
      // outside that feather as well as outside the scrolling viewport.
      padding: EdgeInsets.only(
        top: top > 0 ? top + GlassScrollPage.bottomFeatherExtent : 0,
      ),
      child: Column(
        children: [
          header,
          Expanded(child: ClipRect(child: body)),
        ],
      ),
    );
  }
}
