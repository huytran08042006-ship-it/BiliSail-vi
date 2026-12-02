import 'package:material_ui/material_ui.dart';
import 'package:flutter/widget_previews.dart';

import '../danmaku_send_style_panel.dart';

@Preview(name: 'Điện thoại di động', group: 'Gửi danmaku', size: Size(360, 720))
@Preview(name: 'Máy tính để bàn', group: 'Gửi danmaku', size: Size(480, 600))
@Preview(name: 'Cỡ chữ lớn', group: 'Gửi danmaku', size: Size(320, 600), textScaleFactor: 2)
Widget danmakuSendStylePreview() => MaterialApp(
  home: Scaffold(
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Material(
          child: DanmakuSendStylePanel(
            initialStyle: (mode: 1, color: 0xff6699, colorful: false),
            onApply: (_) {},
            onCancel: () {},
          ),
        ),
      ),
    ),
  ),
);
