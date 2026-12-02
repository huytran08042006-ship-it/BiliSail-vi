import '../../support/material_tooltip_finder.dart';

import 'package:bilisail/shared/ui/danmaku_send_style_button.dart';
import 'package:bilisail/shared/ui/danmaku_send_style_panel.dart';
import 'package:bilisail/shared/ui/player_controls_menu_scope.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'member style applies atomically, reopens and switches back to RGB',
    (tester) async {
      final state = await _pump(tester, vip: true);
      await _open(tester);
      await tester.tap(find.byKey(const ValueKey('danmaku-send-vip')));
      await tester.tap(find.text('Trên cùng'));
      await tester.ensureVisible(find.text('Hoàn tất'));
      await tester.tap(find.text('Hoàn tất'));
      await tester.pumpAndSettle();
      expect(state.style.value, (mode: 5, color: 0xffffff, colorful: true));
      await _open(tester);
      expect(find.text('预览 · 顶部 · 会员彩色'), findsOneWidget);
      await tester.tap(findMaterialTooltip('Màu đỏ'));
      await tester.ensureVisible(find.text('Hoàn tất'));
      await tester.tap(find.text('Hoàn tất'));
      await tester.pumpAndSettle();
      expect(state.style.value, (mode: 5, color: 0xfe0302, colorful: false));
    },
  );

  testWidgets('ordinary accounts cannot enable a member send', (tester) async {
    final state = await _pump(tester);
    await _open(tester);
    final vip = tester.widget<InkWell>(
      find.byKey(const ValueKey('danmaku-send-vip')),
    );
    expect(vip.onTap, isNull);
    expect(state.style.value.colorful, isFalse);
  });

  testWidgets(
    'an expired saved member style requires choosing RGB before applying',
    (tester) async {
      final state = await _pump(tester);
      state.style.value = (mode: 4, color: 1, colorful: true);
      await _open(tester);
      expect(find.byKey(const ValueKey('danmaku-send-hex')), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Hoàn tất'))
            .onPressed,
        isNull,
      );
      await tester.tap(findMaterialTooltip('Trắng'));
      await tester.pump();
      await tester.ensureVisible(find.text('Hoàn tất'));
      await tester.tap(find.text('Hoàn tất'));
      await tester.pumpAndSettle();
      expect(state.style.value, (mode: 4, color: 0xffffff, colorful: false));
    },
  );
  testWidgets('reference palette and legacy choices apply together once', (
    tester,
  ) async {
    final state = await _pump(tester);
    await _open(tester);
    for (final name in [
      'Trắng',
      'Màu đỏ',
      'Trái cam',
      'Hổ phách',
      'Vàng vàng',
      'Màu vàng',
      'Màu vàng-xanh',
      'Màu xanh lá cây',
      'Lục lam',
      'Màu chàm',
      'Xanh nhạt',
      'Hoa hồng đỏ',
      'Màu xám đen',
      'Màu xám',
      'Màu hồng',
      'Vàng',
      'Màu xanh',
    ]) {
      expect(findMaterialTooltip(name), findsOneWidget);
      expect(tester.getSize(findMaterialTooltip(name)), const Size(44, 44));
    }
    await tester.tap(find.text('Đáy'));
    await tester.tap(findMaterialTooltip('Màu đỏ'));
    expect(state.style.value, (mode: 1, color: 0xffffff, colorful: false));
    expect(state.menuChanges, [true]);
    await tester.tap(find.text('Hoàn tất'));
    await tester.pumpAndSettle();
    expect(state.style.value, (mode: 4, color: 0xfe0302, colorful: false));
    expect(state.changes, 1);
    expect(state.menuChanges, [true, false]);
  });

  for (final dismiss in ['Hủy', 'Đóng', 'Escape', '遮罩']) {
    testWidgets('$dismiss discards edits and reopening keeps the saved color', (
      tester,
    ) async {
      final state = await _pump(tester);
      await _open(tester);
      await tester.tap(findMaterialTooltip('Màu xanh lá cây'));
      if (dismiss == 'Hủy') {
        await tester.tap(find.text('Hủy'));
      } else if (dismiss == 'Đóng') {
        await tester.tap(findMaterialTooltip('Đóng bảng kiểu'));
      } else if (dismiss == 'Escape') {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      } else {
        await tester.tapAt(const Offset(1, 1));
      }
      await tester.pumpAndSettle();
      expect(state.changes, 0);
      expect(state.menuChanges, [true, false]);
      await _open(tester);
      expect(find.text('预览 · 滚动 · #FFFFFF'), findsOneWidget);
    });
  }

  testWidgets(
    'hex input validates, accepts pasted RGB and survives reopening',
    (tester) async {
      final state = await _pump(tester);
      await _open(tester);
      await tester.tap(find.text('Màu tùy chỉnh'));
      await tester.pumpAndSettle();
      final hex = find.byKey(const ValueKey('danmaku-send-hex'));
      await tester.enterText(hex, '12');
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Hoàn tất'))
            .onPressed,
        isNull,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.byType(Dialog), findsOneWidget);
      await tester.enterText(hex, '#0012aB');
      await tester.pump();
      expect(find.text('预览 · 滚动 · #0012AB'), findsOneWidget);
      await tester.ensureVisible(find.text('Hoàn tất'));
      await tester.tap(find.text('Hoàn tất'));
      await tester.pumpAndSettle();
      expect(state.style.value.color, 0x0012ab);
      await _open(tester);
      expect(tester.widget<TextField>(hex).controller!.text, '0012AB');
      final red = tester.widget<Slider>(
        find.byKey(const ValueKey('danmaku-send-R')),
      );
      red.onChanged!(255);
      await tester.pump();
      expect(tester.widget<TextField>(hex).controller!.text, 'FF12AB');
    },
  );

  testWidgets('rapid taps open one modal and disabled button cannot reopen', (
    tester,
  ) async {
    await _pump(tester);
    final trigger = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Gửi phong cách đập phá',
    );
    final button = tester.widget<IconButton>(trigger);
    button.onPressed!();
    button.onPressed!();
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    await _pump(tester, enabled: false);
    expect(tester.widget<IconButton>(trigger).onPressed, isNull);
  });

  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.windows,
    TargetPlatform.macOS,
    TargetPlatform.linux,
  ]) {
    for (final size in [
      const Size(320, 640),
      const Size(640, 280),
      const Size(1280, 800),
    ]) {
      testWidgets('$platform fits $size with large text and keyboard', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final state = await _pump(tester, platform: platform, textScale: 2);
        await _open(tester);
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(DanmakuSendStylePanel)).width,
          lessThanOrEqualTo(440),
        );
        await tester.ensureVisible(find.text('Màu tùy chỉnh'));
        await tester.tap(find.text('Màu tùy chỉnh'));
        await tester.pumpAndSettle();
        if (size.height > 400) {
          tester.view.viewInsets = FakeViewPadding(bottom: 200);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpAndSettle();
        }
        final hex = find.byKey(const ValueKey('danmaku-send-hex'));
        await tester.ensureVisible(hex);
        await tester.enterText(hex, '123456');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Hoàn tất'));
        await tester.tap(find.text('Hoàn tất'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(state.style.value.color, 0x123456);
      });
    }
  }
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(findMaterialTooltip('Gửi phong cách đập phá'));
  await tester.pumpAndSettle();
}

final class _State {
  final style = ValueNotifier<({int mode, int color, bool colorful})>((
    mode: 1,
    color: 0xffffff,
    colorful: false,
  ));
  int changes = 0;
  final menuChanges = <bool>[];
}

Future<_State> _pump(
  WidgetTester tester, {
  TargetPlatform platform = TargetPlatform.windows,
  double textScale = 1,
  bool enabled = true,
  bool vip = false,
}) async {
  final state = _State();
  addTearDown(state.style.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: platform),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: PlayerControlsMenuScope(
            onChanged: state.menuChanges.add,
            child: DanmakuSendStyleButton(
              style: state.style,
              enabled: enabled,
              canSendColorful: vip,
              onChanged: (value) {
                state.changes++;
                state.style.value = value;
              },
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return state;
}
