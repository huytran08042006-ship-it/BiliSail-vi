import 'package:bilisail/app/theme.dart';
import 'package:bilisail/features/playback/presentation/casting_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/casting_fakes.dart';

void main() {
  testWidgets(
    'experimental mode reconnect remains reachable in a short large-text dialog',
    (tester) async {
      final h = CastingHarness();
      addTearDown(h.dispose);
      h.devices.found = [castDevice('tv', bilibili: true)];
      await h.controller.search();
      await h.controller.connect(h.devices.found.single);
      h.controller.setTelevisionDanmaku(true);
      tester.view.physicalSize = const Size(320, 280);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(body: CastingDialog(controller: h.controller)),
          ),
        ),
      );
      final reconnect = find.text('Truyền lại theo cài đặt hiện tại');
      await tester.ensureVisible(reconnect);
      await tester.tap(reconnect);
      await tester.pumpAndSettle();
      expect(h.media.receiversResolve, [false, true]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TV danmaku is opt-in and switching back requires an explicit reconnect',
    (tester) async {
      final h = CastingHarness();
      addTearDown(h.dispose);
      h.devices.found = [castDevice('tv', bilibili: true)];
      await h.controller.search();
      await tester.pumpWidget(
        MaterialApp(
          theme: BiliTheme.light(),
          home: Scaffold(body: CastingDialog(controller: h.controller)),
        ),
      );
      final toggle = find.widgetWithText(SwitchListTile, 'Danmaku truyền hình (thử nghiệm)');
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      await tester.ensureVisible(find.text('客厅电视 tv'));
      await tester.tap(find.text('客厅电视 tv'));
      await tester.pumpAndSettle();
      expect(h.media.receiversResolve, [false]);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(h.devices.calls, ['set:tv', 'play:tv']);
      await tester.tap(find.text('Truyền lại theo cài đặt hiện tại'));
      await tester.pumpAndSettle();
      expect(h.media.receiversResolve, [false, true]);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(h.media.receiversResolve, [false, true]);
      await tester.tap(find.text('Truyền lại theo cài đặt hiện tại'));
      await tester.pumpAndSettle();
      expect(h.media.receiversResolve, [false, true, false]);
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'device selection and controls adapt to narrow $brightness dialog',
      (tester) async {
        final h = CastingHarness();
        addTearDown(h.dispose);
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await h.controller.search();
        await tester.pumpWidget(
          MaterialApp(
            theme: brightness == Brightness.dark
                ? BiliTheme.dark()
                : BiliTheme.light(),
            home: Scaffold(body: CastingDialog(controller: h.controller)),
          ),
        );
        expect(find.text('客厅电视 a'), findsOneWidget);
        await tester.tap(find.text('客厅电视 a'));
        await tester.pumpAndSettle();
        expect(find.text('Đúc'), findsOneWidget);
        expect(h.localPauses, 1);
        await tester.tap(find.text('Tạm dừng'));
        await tester.pumpAndSettle();
        expect(find.text('Quá trình ghi màn hình bị tạm dừng'), findsOneWidget);
        await tester.tap(find.text('Tiếp tục'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dừng truyền'));
        await tester.pumpAndSettle();
        expect(find.text('Đúc'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('short large-text dialog scrolls and exposes invalidation', (
    tester,
  ) async {
    final h = CastingHarness();
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(320, 280);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(body: CastingDialog(controller: h.controller)),
        ),
      ),
    );
    h.current = false;
    h.source.value++;
    await tester.pump();
    expect(find.text('Nội dung hoặc tài khoản phát lại đã thay đổi, vui lòng đóng và mở lại quá trình ghi lại màn hình'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
