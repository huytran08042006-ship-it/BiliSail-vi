import '../../support/material_tooltip_finder.dart';

import 'package:bilisail/app/theme.dart';
import 'package:bilisail/domain/responsive_layout_settings.dart';
import 'package:bilisail/features/playback/presentation/player_settings_dialog.dart';
import 'package:bilisail/features/settings/application/settings_controller.dart';
import 'package:bilisail/features/settings/domain/app_settings.dart';
import 'package:bilisail/features/settings/domain/settings_category.dart';
import 'package:bilisail/features/settings/domain/settings_repository.dart';
import 'package:bilisail/features/settings/domain/shortcut_settings.dart';
import 'package:bilisail/features/settings/presentation/settings_screen.dart';
import 'package:bilisail/shared/ui/app_notice.dart';
import 'package:bilisail/shared/ui/android_audio_output_settings.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Android player settings persist the chosen driver and OpenSL mode',
    (tester) async {
      final repository = _SettingsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => showPlayerSettings(context),
                child: const Text('配置'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('配置'));
      await tester.pumpAndSettle();
      final driver = find.byType(DropdownButton<AndroidAudioDriver>);
      final mode = find.byType(DropdownButton<OpenSlPerformanceMode>);
      final scroll = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(mode, 220, scrollable: scroll);
      expect(
        tester.widget<DropdownButton<AndroidAudioDriver>>(driver).value,
        AndroidAudioDriver.auto,
      );
      expect(
        tester.widget<DropdownButton<OpenSlPerformanceMode>>(mode).value,
        OpenSlPerformanceMode.latency,
      );
      Future<void> pick(Finder widget, String label) async {
        await tester.ensureVisible(widget);
        await tester.pumpAndSettle();
        await tester.tap(widget);
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      await pick(mode, 'NONE');
      await pick(driver, 'AudioTrack');
      expect(
        tester.widget<DropdownButton<OpenSlPerformanceMode>>(mode).onChanged,
        isNull,
      );
      expect(repository.settings.androidAudioOutput, (
        driver: AndroidAudioDriver.audiotrack,
        mode: OpenSlPerformanceMode.none,
      ));
      await pick(driver, 'OpenSL ES');
      expect(
        tester.widget<DropdownButton<OpenSlPerformanceMode>>(mode).value,
        OpenSlPerformanceMode.none,
      );
      expect(
        tester.widget<DropdownButton<OpenSlPerformanceMode>>(mode).onChanged,
        isNotNull,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Android audio choices align with neighbouring playback settings on narrow screens',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repository = _SettingsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: const MaterialApp(
            home: Scaffold(
              body: SettingsScreen(category: SettingsCategory.playback),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scroll = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Đầu ra âm thanh'),
        250,
        scrollable: scroll,
      );
      final left = tester.getTopLeft(find.text('Kích thước bộ đệm phát')).dx;
      for (final label in [
        'Phát bài di chuột',
        'Đầu ra âm thanh',
        'Chế độ hiệu suất OpenSL ES',
        defaultAndroidAudioOutput.driverHint,
        defaultAndroidAudioOutput.modeHint,
      ]) {
        expect(tester.getTopLeft(find.text(label)).dx, left, reason: label);
      }
      Finder chip(String label) => find.widgetWithText(ChoiceChip, label);
      final none = chip('NONE');
      await tester.ensureVisible(none);
      await tester.pumpAndSettle();
      await tester.tap(none);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(none).selected, isTrue);
      final track = chip('AudioTrack');
      await tester.ensureVisible(track);
      await tester.pumpAndSettle();
      await tester.tap(track);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(none).onSelected, isNull);
      expect(repository.settings.androidAudioOutput, (
        driver: AndroidAudioDriver.audiotrack,
        mode: OpenSlPerformanceMode.none,
      ));
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('playback cache validates and saves three independent sizes', (
    tester,
  ) async {
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(
            body: SettingsScreen(category: SettingsCategory.playback),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final tile = find.widgetWithText(ListTile, 'Kích thước bộ đệm phát');
    await tester.scrollUntilVisible(
      tile,
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    final save = find.widgetWithText(FilledButton, 'Lưu');
    expect(fields, findsNWidgets(3));
    await tester.enterText(fields.at(0), '0');
    await tester.enterText(fields.at(1), '0');
    await tester.enterText(fields.at(2), '24');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('请输入 1～128 的整数'), findsOneWidget);
    expect(repository.settings.playbackCache, AppSettings.defaultPlaybackCache);

    await tester.enterText(fields.at(0), '32');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.settings.playbackCache, (
      videoForwardMiB: 32,
      videoBackwardMiB: 0,
      liveForwardMiB: 24,
    ));
    expect(find.text('点播前向 32 MiB · 后向 0 MiB\n直播前向 24 MiB'), findsOneWidget);
  });

  for (final inPlayer in [false, true]) {
    testWidgets(
      'official PGC auto skip persists from settings entry: $inPlayer',
      (tester) async {
        final repository = _SettingsRepository();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: inPlayer
                    ? Builder(
                        builder: (context) => TextButton(
                          onPressed: () => showPlayerSettings(context),
                          child: const Text('配置'),
                        ),
                      )
                    : const SettingsScreen(category: SettingsCategory.playback),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (inPlayer) {
          await tester.tap(find.text('配置'));
          await tester.pumpAndSettle();
        }
        final toggle = find.widgetWithText(SwitchListTile, 'Tự động bỏ qua phần ghi công mở đầu/kết thúc chính thức');
        await tester.scrollUntilVisible(
          toggle,
          100,
          scrollable: find
              .descendant(
                of: find.byType(ListView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(repository.settings.autoSkipPgcIntroOutro, isTrue);
        final container = ProviderScope.containerOf(tester.element(toggle));
        container.invalidate(settingsControllerProvider);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final failSave in [false, true]) {
    testWidgets(
      'tab close options allow multiple selections and rollback: $failSave',
      (tester) async {
        final repository = _SettingsRepository()
          ..settings = AppSettings.defaults(
            navigationMode: WorkspaceNavigationMode.multipleTabs,
          )
          ..failSave = failSave;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              builder: AppNoticeHost.builder,
              home: const Scaffold(
                body: SettingsScreen(category: SettingsCategory.appearance),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final label in ['Nút chuột giữa', 'Nút chuột phải', 'Nhấp đúp chuột']) {
          final chip = find.widgetWithText(FilterChip, label);
          expect(tester.widget<FilterChip>(chip).selected, isFalse);
          await tester.ensureVisible(chip);
          await tester.pumpAndSettle();
          await tester.tap(chip);
          await tester.pumpAndSettle();
          expect(tester.widget<FilterChip>(chip).selected, !failSave);
        }
        final container = ProviderScope.containerOf(
          tester.element(find.text('Đóng tab (có nhiều lựa chọn)')),
        );
        container.invalidate(settingsControllerProvider);
        await tester.pumpAndSettle();
        for (final label in ['Nút chuột giữa', 'Nút chuột phải', 'Nhấp đúp chuột']) {
          expect(
            tester
                .widget<FilterChip>(find.widgetWithText(FilterChip, label))
                .selected,
            !failSave,
          );
        }
        expect(repository.settings.closeTabOnMiddleClick, !failSave);
        expect(repository.settings.closeTabOnRightClick, !failSave);
        expect(repository.settings.closeTabOnDoubleClick, !failSave);
        if (!failSave) {
          await tester.tap(find.widgetWithText(FilterChip, 'Nút chuột phải'));
          await tester.pumpAndSettle();
          expect(repository.settings.closeTabOnMiddleClick, isTrue);
          expect(repository.settings.closeTabOnRightClick, isFalse);
          expect(repository.settings.closeTabOnDoubleClick, isTrue);
          for (final mode in ['Trang tab kép', 'Trang tab đơn', 'Nhiều tab']) {
            final chip = find.widgetWithText(ChoiceChip, mode);
            await tester.ensureVisible(chip);
            await tester.pumpAndSettle();
            await tester.tap(chip);
            await tester.pumpAndSettle();
            expect(
              find.text('Đóng tab (có nhiều lựa chọn)'),
              mode == 'Nhiều tab' ? findsOneWidget : findsNothing,
            );
          }
          expect(repository.settings.closeTabOnMiddleClick, isTrue);
          expect(repository.settings.closeTabOnRightClick, isFalse);
          expect(repository.settings.closeTabOnDoubleClick, isTrue);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final failSave in [false, true]) {
    testWidgets('background playback saves, reloads or rolls back: $failSave', (
      tester,
    ) async {
      final repository = _SettingsRepository()..failSave = failSave;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            builder: AppNoticeHost.builder,
            home: const Scaffold(
              body: SettingsScreen(category: SettingsCategory.playback),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final toggle = find.widgetWithText(SwitchListTile, 'Phát ở chế độ nền');
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, failSave);
      expect(repository.settings.backgroundPlayback, failSave);
      if (failSave) {
        expect(find.text('Lưu cài đặt thất bại, vui lòng thử lại'), findsOneWidget);
      }
      ProviderScope.containerOf(tester.element(toggle))
          .invalidate(settingsControllerProvider);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, failSave);
      expect(tester.takeException(), isNull);
    });
  }

  for (final failSave in [false, true]) {
    testWidgets(
      'playback sidebar setting saves or rolls back (failure: $failSave)',
      (tester) async {
        final repository = _SettingsRepository()..failSave = failSave;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              builder: AppNoticeHost.builder,
              home: const Scaffold(
                body: SettingsScreen(category: SettingsCategory.playback),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final toggle = find.widgetWithText(SwitchListTile, 'Tự động đóng thanh bên của trang phát');
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(repository.settings.autoCollapsePlaybackSidebar, !failSave);
        expect(tester.widget<SwitchListTile>(toggle).value, !failSave);
        if (failSave) {
          expect(find.text('Lưu cài đặt thất bại, vui lòng thử lại'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final player in [false, true]) {
    testWidgets(
      'custom rates are editable from settings entry player=$player',
      (tester) async {
        final repository = _SettingsRepository();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: player
                    ? Builder(
                        builder: (context) => TextButton(
                          onPressed: () => showPlayerSettings(context),
                          child: const Text('打开配置'),
                        ),
                      )
                    : const SettingsScreen(category: SettingsCategory.playback),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (player) {
          await tester.tap(find.text('打开配置'));
          await tester.pumpAndSettle();
        }
        final add = find.text('Thêm tốc độ gấp đôi');
        if (player) {
          await tester.scrollUntilVisible(
            add,
            250,
            scrollable: find
                .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
        await tester.ensureVisible(add);
        await tester.pumpAndSettle();
        await tester.tap(add);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), '1.75');
        await tester.tap(find.text('Thêm'));
        await tester.pumpAndSettle();
        expect(repository.settings.playbackRates, contains(1.75));
        if (player) {
          final dropdown = find.byType(DropdownButton<double>);
          await tester.ensureVisible(dropdown);
          await tester.pumpAndSettle();
          await tester.tap(dropdown);
          await tester.pumpAndSettle();
          await tester.tap(find.text('1.75x').last);
        } else {
          final choice = find.widgetWithText(ChoiceChip, '1.75x');
          await tester.ensureVisible(choice);
          await tester.pumpAndSettle();
          await tester.tap(choice);
        }
        await tester.pumpAndSettle();
        expect(repository.settings.defaultPlaybackRate, 1.75);
        final remove = findMaterialTooltip('删除 1.75x');
        if (player) {
          await tester.scrollUntilVisible(
            remove,
            -200,
            scrollable: find
                .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
        await tester.ensureVisible(remove);
        await tester.pumpAndSettle();
        await tester.tap(remove);
        await tester.pumpAndSettle();
        expect(repository.settings.defaultPlaybackRate, 1);
        expect(repository.settings.playbackRates, isNot(contains(1.75)));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final failSave in [false, true]) {
    testWidgets(
      'player configuration saves playback mode or rolls back: $failSave',
      (tester) async {
        final repository = _SettingsRepository()..failSave = failSave;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showPlayerSettings(context),
                    child: const Text('Cấu hình phát'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cấu hình phát'));
        await tester.pumpAndSettle();
        final dropdown = find.byType(DropdownButton<PlaybackMode>);
        await tester.ensureVisible(dropdown);
        await tester.pumpAndSettle();
        expect(find.text('Trang nổi bật luôn quay vòng qua một tập duy nhất.'), findsOneWidget);
        await tester.tap(dropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Vòng lặp danh sách').last);
        await tester.pumpAndSettle();
        expect(
          repository.settings.playbackMode,
          failSave ? PlaybackMode.pause : PlaybackMode.listLoop,
        );
        expect(
          tester.widget<DropdownButton<PlaybackMode>>(dropdown).value,
          repository.settings.playbackMode,
        );
        if (failSave) expect(find.text('Lưu cài đặt thất bại, vui lòng thử lại'), findsOneWidget);
      },
    );
  }
  for (final failSave in [false, true]) {
    testWidgets('default dynamic tab saves or rolls back: $failSave', (
      tester,
    ) async {
      final repository = _SettingsRepository()..failSave = failSave;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            builder: AppNoticeHost.builder,
            home: const Scaffold(body: SettingsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final video = find.widgetWithText(ChoiceChip, 'Cập nhật video');
      final all = find.widgetWithText(ChoiceChip, 'Bảng tin');
      expect(find.text('Nhãn mặc định của trang động'), findsOneWidget);
      expect(tester.widget<ChoiceChip>(all).selected, isTrue);
      await tester.ensureVisible(video);
      await tester.pumpAndSettle();
      await tester.tap(video);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(video).selected, !failSave);
      expect(
        repository.settings.defaultDynamicTab,
        failSave ? DynamicPageTab.dynamic : DynamicPageTab.videoDynamic,
      );
      expect(repository.settings.theme, AppThemePreference.system);
      if (failSave) {
        expect(find.text('Lưu cài đặt thất bại, vui lòng thử lại'), findsOneWidget);
      }
      ProviderScope.containerOf(tester.element(video))
          .invalidate(settingsControllerProvider);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(video).selected, !failSave);
      expect(tester.takeException(), isNull);
    });
  }
  for (final failSave in [false, true]) {
    testWidgets('rate memory saves or rolls back: $failSave', (tester) async {
      final repository = _SettingsRepository()
        ..settings = AppSettings(defaultPlaybackRate: 1.25)
        ..failSave = failSave;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            builder: AppNoticeHost.builder,
            home: const Scaffold(
              body: SettingsScreen(category: SettingsCategory.playback),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final toggle = find.widgetWithText(SwitchListTile, 'Tốc độ phát lại bộ nhớ');
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, failSave);
      expect(repository.settings.rememberPlaybackRate, failSave);
      expect(repository.settings.defaultPlaybackRate, 1.25);
      if (failSave) {
        expect(find.text('Lưu cài đặt thất bại, vui lòng thử lại'), findsOneWidget);
      }
      ProviderScope.containerOf(tester.element(toggle))
          .invalidate(settingsControllerProvider);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, failSave);
      if (!failSave) {
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(repository.settings.rememberPlaybackRate, isTrue);
      }
      expect(tester.takeException(), isNull);
    });
  }
  for (final failSave in [false, true]) {
    testWidgets(
      'global volume memory retains defaults and rolls back on failure: $failSave',
      (tester) async {
        final repository = _SettingsRepository()
          ..settings = AppSettings(defaultVolume: 35.5)
          ..failSave = failSave;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              builder: AppNoticeHost.builder,
              home: const Scaffold(
                body: SettingsScreen(category: SettingsCategory.playback),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final toggle = find.widgetWithText(SwitchListTile, 'Bộ nhớ âm lượng toàn cầu');
        final slider = find.byWidgetPredicate(
          (widget) => widget is Slider && widget.divisions == null,
        );
        expect(tester.widget<Slider>(slider).onChanged, isNotNull);
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(repository.settings.rememberVolumeGlobally, !failSave);
        expect(repository.settings.defaultVolume, 35.5);
        expect(tester.widget<SwitchListTile>(toggle).value, !failSave);
        expect(
          tester.widget<Slider>(slider).onChanged,
          failSave ? isNotNull : isNull,
        );
        expect(tester.widget<Slider>(slider).value, 35.5);
        if (failSave) {
          expect(find.text('Lưu cài đặt thất bại, vui lòng thử lại'), findsOneWidget);
        } else {
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(repository.settings.rememberVolumeGlobally, isFalse);
          expect(tester.widget<Slider>(slider).onChanged, isNotNull);
          expect(repository.settings.defaultVolume, 35.5);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final failSave in [false, true]) {
    testWidgets('default comments save or roll back (failure: $failSave)', (
      tester,
    ) async {
      final repository = _SettingsRepository()..failSave = failSave;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            builder: AppNoticeHost.builder,
            home: const Scaffold(
              body: SettingsScreen(category: SettingsCategory.playback),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final toggle = find.widgetWithText(SwitchListTile, 'Khu vực bình luận được hiển thị theo mặc định khi vào trang phát.');
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(repository.settings.defaultShowComments, !failSave);
      expect(repository.settings.autoPlay, isTrue);
      expect(tester.widget<SwitchListTile>(toggle).value, !failSave);
      if (failSave) {
        expect(find.text('Lưu cài đặt thất bại, vui lòng thử lại'), findsOneWidget);
      }
      ProviderScope.containerOf(tester.element(toggle))
          .invalidate(settingsControllerProvider);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, !failSave);
      if (!failSave) {
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(repository.settings.defaultShowComments, isFalse);
      }
      expect(tester.takeException(), isNull);
    });
  }
  for (final player in [false, true]) {
    for (final failSave in [false, true]) {
      testWidgets(
        'player swipe toggle saves or rolls back (player: $player, failure: $failSave)',
        (tester) async {
          final repository = _SettingsRepository()..failSave = failSave;
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                settingsRepositoryProvider.overrideWithValue(repository),
              ],
              child: MaterialApp(
                builder: AppNoticeHost.builder,
                home: player
                    ? Builder(
                        builder: (context) => Scaffold(
                          body: TextButton(
                            onPressed: () => showPlayerSettings(context),
                            child: const Text('open'),
                          ),
                        ),
                      )
                    : const Scaffold(
                        body: SettingsScreen(
                          category: SettingsCategory.playback,
                        ),
                      ),
              ),
            ),
          );
          if (player) await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          final toggle = find.widgetWithText(
            SwitchListTile,
            player ? 'Trượt để điều chỉnh độ sáng và âm lượng (độ sáng bên trái, âm lượng bên phải)' : 'Trượt để điều chỉnh độ sáng và âm lượng',
          );
          await tester.scrollUntilVisible(
            toggle,
            120,
            scrollable: find
                .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await Scrollable.ensureVisible(tester.element(toggle), alignment: .5);
          await tester.pumpAndSettle();
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(repository.settings.fullscreenSwipeControls, failSave);
          expect(tester.widget<SwitchListTile>(toggle).value, failSave);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets(
    'reset requires confirmation, applies defaults and reloads them',
    (tester) async {
      const defaults = AppSettings.defaults(
        danmakuArea: .5,
        danmakuFontScale: .6,
      );
      final repository = _SettingsRepository()
        ..settings = defaults.copyWith(
          defaultShowComments: true,
          fullscreenSwipeControls: false,
          sidebarStyle: SidebarStyle.expanded,
          sidebarCollapsed: true,
          theme: AppThemePreference.dark,
          danmakuArea: 1,
          shortcuts: const ShortcutSettings.defaults().withEnabled(false),
        );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsRepositoryProvider.overrideWithValue(repository),
            settingsDefaultsProvider.overrideWithValue(defaults),
          ],
          child: MaterialApp(
            builder: AppNoticeHost.builder,
            home: const Scaffold(body: SettingsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final reset = find.byKey(const ValueKey('reset-settings'));
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(repository.settings.theme, AppThemePreference.dark);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(repository.settings.theme, AppThemePreference.dark);
      expect(tester.widget<TextButton>(reset).onPressed, isNotNull);
      await tester.tap(reset);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận khôi phục'));
      await tester.pumpAndSettle();
      expect(repository.settings.theme, AppThemePreference.system);
      expect(repository.settings.defaultShowComments, isFalse);
      expect(repository.settings.danmakuArea, .5);
      expect(repository.settings.danmakuFontScale, .6);
      expect(repository.settings.shortcuts.enabled, isTrue);
      expect(repository.settings.fullscreenSwipeControls, isTrue);
      expect(repository.settings.sidebarStyle, SidebarStyle.compact);
      expect(repository.settings.sidebarCollapsed, isFalse);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Theo dõi hệ thống'))
            .selected,
        isTrue,
      );
      expect(find.text('Đã khôi phục cài đặt mặc định cho nền tảng hiện tại'), findsOneWidget);
      final container = ProviderScope.containerOf(tester.element(reset));
      container.invalidate(settingsControllerProvider);
      await tester.pumpAndSettle();
      expect(
        container.read(settingsControllerProvider).requireValue.danmakuArea,
        .5,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reset failure keeps the saved preference and reports the failure',
    (tester) async {
      final repository = _SettingsRepository()
        ..settings = const AppSettings.defaults().copyWith(
          theme: AppThemePreference.dark,
        )
        ..failSave = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            builder: AppNoticeHost.builder,
            home: const Scaffold(
              body: SettingsScreen(category: SettingsCategory.playback),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reset-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận khôi phục'));
      await tester.pumpAndSettle();
      expect(repository.settings.theme, AppThemePreference.dark);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(
        container.read(settingsControllerProvider).requireValue.theme,
        AppThemePreference.dark,
      );
      expect(find.text('Không khôi phục được cài đặt mặc định, vui lòng thử lại'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('title and category strip stay above the scrolling settings', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(_SettingsRepository()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SettingsScreen(category: SettingsCategory.shortcuts),
          ),
        ),
      ),
    );
    final title = find.byKey(const ValueKey('settings-page-title'));
    final strip = find.byKey(const ValueKey('settings-category-strip'));
    final content = find.byKey(const PageStorageKey('settings-shortcuts'));
    final reset = find.byKey(const ValueKey('reset-settings'));
    final export = find.byKey(const ValueKey('export-logs'));
    for (final width in [320.0, 375.0, 599.0, 600.0, 1280.0, 320.0]) {
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpAndSettle();
      expect(find.text('Cài đặt'), findsOneWidget);
      expect(tester.getTopLeft(title).dx, 20);
      final resetRect = tester.getRect(reset);
      final exportRect = tester.getRect(export);
      expect(reset.hitTestable(), findsOneWidget);
      expect(export.hitTestable(), findsOneWidget);
      expect(resetRect.center.dy, exportRect.center.dy);
      expect(exportRect.left - resetRect.right, closeTo(8, .01));
      expect(exportRect.right, width - 20);
      expect(resetRect.center.dy, tester.getCenter(title).dy);
      expect(resetRect.left, greaterThan(tester.getRect(title).right));
      if (width < 600) {
        expect(findMaterialTooltip('Khôi phục cài đặt mặc định'), findsOneWidget);
        expect(findMaterialTooltip('Xuất nhật ký'), findsOneWidget);
        expect(resetRect.size, const Size(48, 48));
        expect(exportRect.size, const Size(48, 48));
      } else {
        expect(find.text('Khôi phục cài đặt mặc định'), findsOneWidget);
        expect(find.text('Xuất nhật ký'), findsOneWidget);
      }
      expect(
        tester.getTopLeft(strip).dy,
        greaterThanOrEqualTo(exportRect.bottom),
      );
      expect(
        tester.getTopLeft(content).dy,
        greaterThan(tester.getBottomLeft(strip).dy),
      );
      final headerRect = tester.getRect(title);
      final stripRect = tester.getRect(strip);
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(of: content, matching: find.byType(Scrollable))
                .first,
          )
          .position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.getRect(title), headerRect);
      expect(tester.getRect(strip), stripRect);
      expect(tester.takeException(), isNull);
    }
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(reset).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'desktop category strip keeps horizontal wheel and local selection',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsRepositoryProvider.overrideWithValue(_SettingsRepository()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.windows),
            home: const Scaffold(body: SettingsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final strip = find.byKey(const ValueKey('settings-category-strip'));
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: strip, matching: find.byType(Scrollable)).first,
          )
          .position;
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(strip),
          scrollDelta: const Offset(0, 160),
        ),
      );
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0));
      expect(
        find.byKey(const PageStorageKey('settings-appearance')),
        findsOneWidget,
      );
      final category = find.byKey(const ValueKey('settings-category-cache'));
      await tester.ensureVisible(category);
      await tester.pumpAndSettle();
      await tester.tap(category);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const PageStorageKey('settings-cache')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('settings-page-title')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final fail in [false, true]) {
    testWidgets(
      'appearance switches wheel animation and rolls back failures: $fail',
      (tester) async {
        final repository = _SettingsRepository()
          ..settings = AppSettings(wheelDampingRatio: .75)
          ..failSave = fail;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              builder: AppNoticeHost.builder,
              home: const Scaffold(body: SettingsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final spring = find.widgetWithText(ChoiceChip, 'Mùa xuân ban đầu');
        final chromium = find.widgetWithText(ChoiceChip, 'Crom mịn');
        await tester.ensureVisible(spring);
        await tester.pumpAndSettle();
        expect(tester.widget<ChoiceChip>(spring).selected, isTrue);
        await tester.tap(chromium);
        await tester.pumpAndSettle();
        expect(
          repository.settings.wheelScrollAnimation,
          fail ? WheelScrollAnimation.spring : WheelScrollAnimation.chromium,
        );
        expect(tester.widget<ChoiceChip>(chromium).selected, !fail);
        expect(repository.settings.wheelDampingRatio, .75);
        if (fail) {
          expect(find.text('Lưu cài đặt thất bại, vui lòng thử lại'), findsOneWidget);
        } else {
          expect(find.text('滚轮阻尼比 · 0.75'), findsNothing);
          final container = ProviderScope.containerOf(tester.element(spring));
          container.invalidate(settingsControllerProvider);
          await tester.pumpAndSettle();
          expect(tester.widget<ChoiceChip>(chromium).selected, isTrue);
          await tester.ensureVisible(spring);
          await tester.pumpAndSettle();
          await tester.tap(spring);
          await tester.pumpAndSettle();
          expect(
            repository.settings.wheelScrollAnimation,
            WheelScrollAnimation.spring,
          );
          expect(repository.settings.wheelDampingRatio, .75);
          expect(find.text('滚轮阻尼比 · 0.75'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'appearance wheel damping saves, reloads and restores the default',
    (tester) async {
      final repository = _SettingsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: const MaterialApp(home: Scaffold(body: SettingsScreen())),
        ),
      );
      await tester.pumpAndSettle();
      final springChoice = find.text('Mùa xuân ban đầu');
      await tester.ensureVisible(springChoice);
      await tester.pumpAndSettle();
      await tester.tap(springChoice);
      await tester.pumpAndSettle();
      final slider = find.byWidgetPredicate(
        (widget) => widget is Slider && widget.min == .5 && widget.max == 2,
      );
      await tester.ensureVisible(slider);
      await tester.pumpAndSettle();
      final reset = find.byKey(const ValueKey('reset-wheel-damping-ratio'));
      expect(tester.widget<TextButton>(reset).onPressed, isNull);
      expect(find.text('滚轮阻尼比 · 1.30'), findsOneWidget);
      final control = tester.widget<Slider>(slider);
      control.onChanged?.call(1.55);
      await tester.pump();
      expect(repository.settings.wheelDampingRatio, 1.3);
      control.onChangeEnd?.call(1.55);
      await tester.pumpAndSettle();
      expect(repository.settings.wheelDampingRatio, 1.55);
      expect(find.text('滚轮阻尼比 · 1.55'), findsOneWidget);
      final container = ProviderScope.containerOf(tester.element(slider));
      container.invalidate(settingsControllerProvider);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(slider).value, 1.55);
      await tester.ensureVisible(reset);
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(repository.settings.wheelDampingRatio, 1.3);
      expect(find.text('滚轮阻尼比 · 1.30'), findsOneWidget);
      expect(tester.widget<TextButton>(reset).onPressed, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  for (final fail in [false, true]) {
    testWidgets(
      'wheel parameter controls persist, reload and handle failure=$fail',
      (tester) async {
        final repository = _SettingsRepository()
          ..settings = AppSettings(
            wheelScrollAnimation: WheelScrollAnimation.chromium,
            wheelDampingRatio: .75,
          )
          ..failSave = fail;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              builder: AppNoticeHost.builder,
              home: const Scaffold(body: SettingsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final impulse = find.widgetWithText(ChoiceChip, 'Impulse');
        await tester.ensureVisible(impulse);
        await tester.pumpAndSettle();
        await tester.tap(impulse);
        await tester.pumpAndSettle();
        expect(
          repository.settings.chromiumScrollCurve,
          fail ? ChromiumScrollCurve.easeInOut : ChromiumScrollCurve.impulse,
        );
        final distance = find.byWidgetPredicate(
          (widget) => widget is Slider && widget.min == .25 && widget.max == 4,
        );
        await tester.ensureVisible(distance);
        await tester.pumpAndSettle();
        expect(tester.widget<Slider>(distance).divisions, 75);
        tester.widget<Slider>(distance).onChanged?.call(1.75);
        await tester.pump();
        expect(repository.settings.wheelScrollDistanceMultiplier, 1);
        tester.widget<Slider>(distance).onChangeEnd?.call(1.75);
        await tester.pumpAndSettle();
        expect(
          repository.settings.wheelScrollDistanceMultiplier,
          fail ? 1 : 1.75,
        );
        final duration = find.byWidgetPredicate(
          (widget) => widget is Slider && widget.min == .25 && widget.max == 3,
        );
        await tester.ensureVisible(duration);
        await tester.pumpAndSettle();
        tester.widget<Slider>(duration).onChangeEnd?.call(2.5);
        await tester.pumpAndSettle();
        expect(
          repository.settings.wheelScrollDurationMultiplier,
          fail ? 1.3 : 2.5,
        );
        if (fail) {
          expect(find.text('Lưu cài đặt thất bại, vui lòng thử lại'), findsOneWidget);
        } else {
          final container = ProviderScope.containerOf(tester.element(duration));
          container.invalidate(settingsControllerProvider);
          await tester.pumpAndSettle();
          expect(tester.widget<Slider>(distance).value, 1.75);
          expect(tester.widget<Slider>(duration).value, 2.5);
          final multi = find.widgetWithText(ChoiceChip, 'Làm mịn đa nền tảng');
          await tester.ensureVisible(multi);
          await tester.pumpAndSettle();
          await tester.tap(multi);
          await tester.pumpAndSettle();
          expect(
            repository.settings.wheelScrollAnimation,
            WheelScrollAnimation.multiplatform,
          );
          expect(find.text('Impulse'), findsNothing);
          final reset = find.byKey(
            const ValueKey('reset-wheel-scroll-parameters'),
          );
          await tester.ensureVisible(reset);
          await tester.pumpAndSettle();
          await tester.tap(reset);
          await tester.pumpAndSettle();
          expect(
            repository.settings.chromiumScrollCurve,
            ChromiumScrollCurve.easeInOut,
          );
          expect(repository.settings.wheelScrollDistanceMultiplier, 1);
          expect(repository.settings.wheelScrollDurationMultiplier, 1.3);
          expect(
            repository.settings.wheelScrollAnimation,
            WheelScrollAnimation.multiplatform,
          );
          expect(repository.settings.wheelDampingRatio, .75);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final inPlayer in [false, true]) {
    testWidgets('subtitle bottom distance saves 240 px (player: $inPlayer)', (
      tester,
    ) async {
      final repository = _SettingsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: Scaffold(
              body: inPlayer
                  ? Builder(
                      builder: (context) => TextButton(
                        onPressed: () => showPlayerSettings(context, tab: 2),
                        child: const Text('字幕设置'),
                      ),
                    )
                  : const SettingsScreen(category: SettingsCategory.subtitles),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (inPlayer) {
        await tester.tap(find.text('字幕设置'));
        await tester.pumpAndSettle();
      }
      final slider = find.byWidgetPredicate(
        (widget) => widget is Slider && widget.max == 240,
      );
      await tester.scrollUntilVisible(
        slider,
        100,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(slider);
      await tester.pumpAndSettle();
      await tester.drag(slider, const Offset(800, 0));
      await tester.pumpAndSettle();
      expect(repository.settings.subtitleBottomPadding, 240);
      final container = ProviderScope.containerOf(tester.element(slider));
      container.invalidate(settingsControllerProvider);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(slider).value, 240);
    });
    testWidgets('sponsor button distance saves 240 px (player: $inPlayer)', (
      tester,
    ) async {
      final repository = _SettingsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: Scaffold(
              body: inPlayer
                  ? Builder(
                      builder: (context) => TextButton(
                        onPressed: () => showPlayerSettings(context, tab: 3),
                        child: const Text('空降设置'),
                      ),
                    )
                  : const SettingsScreen(
                      category: SettingsCategory.sponsorBlock,
                    ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (inPlayer) {
        await tester.tap(find.text('空降设置'));
        await tester.pumpAndSettle();
      }
      final slider = find.byWidgetPredicate(
        (widget) => widget is Slider && widget.max == 240,
      );
      await tester.ensureVisible(slider);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(slider).value, 120);
      await tester.drag(slider, const Offset(800, 0));
      await tester.pumpAndSettle();
      expect(repository.settings.sponsorBlockBottomPadding, 240);
      final container = ProviderScope.containerOf(tester.element(slider));
      container.invalidate(settingsControllerProvider);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(slider).value, 240);
    });
  }
  for (final inPlayer in [false, true]) {
    testWidgets(
      'high energy toggle persists in both settings entries: $inPlayer',
      (tester) async {
        final repository = _SettingsRepository();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: inPlayer
                    ? Builder(
                        builder: (context) => TextButton(
                          onPressed: () => showPlayerSettings(context),
                          child: const Text('配置'),
                        ),
                      )
                    : const SettingsScreen(category: SettingsCategory.playback),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (inPlayer) {
          await tester.tap(find.text('配置'));
          await tester.pumpAndSettle();
        }
        final toggle = find.widgetWithText(
          SwitchListTile,
          inPlayer ? 'Thanh tiến trình năng lượng cao (không hiển thị khi có chương)' : 'Thanh tiến trình năng lượng cao',
        );
        await tester.scrollUntilVisible(
          toggle,
          120,
          scrollable: find
              .descendant(
                of: find.byType(ListView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await Scrollable.ensureVisible(tester.element(toggle), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(repository.settings.highEnergyProgressEnabled, isTrue);
        expect(repository.settings.danmakuEnabled, isTrue);
        final container = ProviderScope.containerOf(tester.element(toggle));
        container.invalidate(settingsControllerProvider);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      },
    );
  }
  for (final inPlayer in [false, true]) {
    testWidgets('live default quality saves separately (player: $inPlayer)', (
      tester,
    ) async {
      final repository = _SettingsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: Scaffold(
              body: inPlayer
                  ? Builder(
                      builder: (context) => ElevatedButton(
                        onPressed: () => showPlayerSettings(context),
                        child: const Text('Cấu hình phát'),
                      ),
                    )
                  : const SettingsScreen(category: SettingsCategory.playback),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (inPlayer) {
        await tester.tap(find.text('Cấu hình phát'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Độ phân giải mặc định của video'),
          120,
          scrollable: find
              .descendant(
                of: find.byType(ListView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
      }
      expect(find.text('Độ phân giải mặc định của video'), findsOneWidget);
      if (inPlayer) {
        await tester.scrollUntilVisible(
          find.text('Định nghĩa mặc định phát sóng trực tiếp'),
          120,
          scrollable: find
              .descendant(
                of: find.byType(ListView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
      }
      expect(find.text('Định nghĩa mặc định phát sóng trực tiếp'), findsOneWidget);
      final liveDropdown = find.byKey(const ValueKey('preferred-live-quality'));
      for (final (label, quality) in [('Tự động', 0), ('Siêu nét', 250)]) {
        final choice = find.widgetWithText(ChoiceChip, label);
        if (inPlayer) {
          await Scrollable.ensureVisible(
            tester.element(liveDropdown),
            alignment: .5,
          );
          await tester.pumpAndSettle();
          await tester.tap(liveDropdown);
          await tester.pumpAndSettle();
          await tester.tap(find.text(label).last);
        } else {
          await tester.ensureVisible(choice);
          await tester.pumpAndSettle();
          await tester.tap(choice);
        }
        await tester.pumpAndSettle();
        expect(repository.settings.preferredLiveQuality, quality);
        expect(repository.settings.preferredQuality, 80);
        final container = ProviderScope.containerOf(
          tester.element(find.text('Định nghĩa mặc định phát sóng trực tiếp')),
        );
        container.invalidate(settingsControllerProvider);
        await tester.pumpAndSettle();
        if (inPlayer) {
          expect(
            tester.widget<DropdownButton<int>>(liveDropdown).value,
            quality,
          );
        } else {
          expect(tester.widget<ChoiceChip>(choice).selected, isTrue);
        }
      }
      final videoTile = find.widgetWithText(ListTile, 'Độ phân giải mặc định của video');
      if (inPlayer) {
        await tester.scrollUntilVisible(
          videoTile,
          -180,
          scrollable: find
              .descendant(
                of: find.byType(ListView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        final videoDropdown = find.descendant(
          of: videoTile,
          matching: find.byType(DropdownButton<int>),
        );
        await tester.ensureVisible(videoDropdown);
        await tester.pumpAndSettle();
        await tester.tap(videoDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('720P60').last);
      } else {
        final videoChoice = find.widgetWithText(ChoiceChip, '720P60');
        await tester.ensureVisible(videoChoice);
        await tester.pumpAndSettle();
        await tester.tap(videoChoice);
      }
      await tester.pumpAndSettle();
      expect(repository.settings.preferredQuality, 74);
      expect(repository.settings.preferredLiveQuality, 250);
      expect(tester.takeException(), isNull);
    });
  }
  for (final failSave in [false, true]) {
    testWidgets(
      'hover playback toggle saves or rolls back (failure: $failSave)',
      (tester) async {
        final repository = _SettingsRepository()..failSave = failSave;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              builder: AppNoticeHost.builder,
              home: const Scaffold(
                body: SettingsScreen(category: SettingsCategory.playback),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final toggle = find.widgetWithText(SwitchListTile, 'Phát bài di chuột');
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(repository.settings.videoCardHoverPlayback, failSave);
        expect(repository.settings.autoPlay, isTrue);
        expect(tester.widget<SwitchListTile>(toggle).value, failSave);
        if (failSave) {
          expect(find.text('Lưu cài đặt thất bại, vui lòng thử lại'), findsOneWidget);
        }
        ProviderScope.containerOf(tester.element(toggle))
            .invalidate(settingsControllerProvider);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, failSave);
      },
    );
  }

  testWidgets('playback mode saves and reloads independently', (tester) async {
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(
            body: SettingsScreen(category: SettingsCategory.playback),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final toggle = find.byType(DropdownButton<PlaybackMode>);
    expect(
      tester.widget<DropdownButton<PlaybackMode>>(toggle).value,
      PlaybackMode.pause,
    );
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    expect(find.textContaining('精选页始终单集循环'), findsOneWidget);
    for (final mode in PlaybackMode.values) {
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.text(mode.label).last);
      await tester.pumpAndSettle();
      expect(repository.settings.playbackMode, mode);
      expect(repository.settings.autoPlay, isTrue);
      ProviderScope.containerOf(tester.element(toggle))
          .invalidate(settingsControllerProvider);
      await tester.pumpAndSettle();
      expect(tester.widget<DropdownButton<PlaybackMode>>(toggle).value, mode);
    }
  });
  for (final failSave in [false, true]) {
    testWidgets(
      'related autoplay saves independently and rolls back: $failSave',
      (tester) async {
        final repository = _SettingsRepository()..failSave = failSave;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              builder: AppNoticeHost.builder,
              home: const Scaffold(
                body: SettingsScreen(category: SettingsCategory.playback),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final toggle = find.widgetWithText(SwitchListTile, 'Phát liên tục các video liên quan');
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(repository.settings.continuousRelatedPlayback, !failSave);
        expect(repository.settings.continuousPlayback, isFalse);
        expect(repository.settings.autoPlay, isTrue);
        ProviderScope.containerOf(tester.element(toggle))
            .invalidate(settingsControllerProvider);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, !failSave);
      },
    );
  }
  for (final inPlayer in [false, true]) {
    testWidgets('player control modes save and reload (player: $inPlayer)', (
      tester,
    ) async {
      final repository = _SettingsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: Scaffold(
              body: inPlayer
                  ? Builder(
                      builder: (context) => ElevatedButton(
                        onPressed: () => showPlayerSettings(context),
                        child: const Text('Cấu hình phát'),
                      ),
                    )
                  : const SettingsScreen(category: SettingsCategory.playback),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (inPlayer) {
        await tester.tap(find.text('Cấu hình phát'));
        await tester.pumpAndSettle();
      }
      final click = find.widgetWithText(ChoiceChip, 'Nhấp chuột');
      final dynamic = find.widgetWithText(ChoiceChip, 'Bảng tin');
      expect(tester.widget<ChoiceChip>(click).selected, isTrue);
      for (final (choice, mode) in [
        (dynamic, PlayerControlsMode.dynamic),
        (click, PlayerControlsMode.click),
      ]) {
        await tester.ensureVisible(choice);
        await tester.tap(choice);
        await tester.pumpAndSettle();
        expect(repository.settings.playerControlsMode, mode);
        final container = ProviderScope.containerOf(tester.element(choice));
        container.invalidate(settingsControllerProvider);
        await tester.pumpAndSettle();
        expect(tester.widget<ChoiceChip>(choice).selected, isTrue);
      }
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('playback CDN choices persist and default to automatic', (
    tester,
  ) async {
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(
            body: SettingsScreen(category: SettingsCategory.playback),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final (label, preference) in [
      ('Ưu tiên CDN thông thường', MediaCdnPreference.regular),
      ('Ưu tiên đám mây Tencent', MediaCdnPreference.tencent),
      ('Tự động (mặc định)', MediaCdnPreference.automatic),
    ]) {
      final tile = find.byKey(const ValueKey('cdn-settings'));
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      final choice = find.byKey(ValueKey('cdn-option-${preference.name}'));
      expect(find.text(label), findsOneWidget);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(repository.settings.mediaCdn, preference);
      expect(find.text('当前：$label · 点击选择并测速'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
  testWidgets('appearance saves independent card cover ratios', (tester) async {
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: SettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();
    const labels = {
      CardCoverGroup.home: 'Tỷ lệ bìa thẻ nhà',
      CardCoverGroup.videoDynamic: 'Tỷ lệ bìa thẻ động',
      CardCoverGroup.mine: 'Tỷ lệ bìa thẻ của tôi',
    };
    Finder choice(CardCoverGroup group, String label) => find.descendant(
      of: find
          .ancestor(
            of: find.text(labels[group]!),
            matching: find.byType(Column),
          )
          .first,
      matching: find.widgetWithText(ChoiceChip, label),
    );
    for (final group in labels.keys) {
      expect(tester.widget<ChoiceChip>(choice(group, '16:9')).selected, isTrue);
      for (final (label, ratio) in [
        ('4:3', CardCoverRatio.standard),
        ('16:9', CardCoverRatio.widescreen),
      ]) {
        final chip = choice(group, label);
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
        for (final page in labels.keys) {
          expect(
            repository.settings.responsiveLayout.cardCoverRatioFor(page),
            page == group ? ratio : CardCoverRatio.widescreen,
          );
        }
        expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
      }
    }
  });

  testWidgets('appearance saves the shared playback sidebar width on release', (
    tester,
  ) async {
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: SettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();
    final slider = find.byWidgetPredicate(
      (widget) => widget is Slider && widget.min == 300 && widget.max == 420,
    );
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    final control = tester.widget<Slider>(slider);
    expect(control.value, 380);
    expect(control.divisions, 12);
    control.onChanged!(300);
    await tester.pump();
    expect(find.text('播放页右侧栏宽度 · 300 逻辑像素'), findsOneWidget);
    expect(repository.settings.responsiveLayout.playbackSidebarWidth, 380);
    control.onChangeEnd!(300);
    await tester.pumpAndSettle();
    expect(repository.settings.responsiveLayout.playbackSidebarWidth, 300);
    expect(tester.widget<Slider>(slider).value, 300);
  });

  testWidgets('appearance sets each playback page split style independently', (
    tester,
  ) async {
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: SettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();
    Finder choice(String group, String title) => find.descendant(
      of: find
          .ancestor(of: find.text(group), matching: find.byType(Column))
          .first,
      matching: find.widgetWithText(ChoiceChip, title),
    );
    const choices = [
      ('Kiểu bố cục trang video bên trái và bên phải', 'Thông tin bên dưới'),
      ('Phong cách bố cục bên trái và bên phải của trang kịch', 'Tự động'),
      ('Trang trực tiếp kiểu bố cục trái và phải', 'Thông tin bên dưới'),
    ];
    for (final (group, _) in choices) {
      expect(
        tester.widget<ChoiceChip>(choice(group, 'Thông tin bên phải')).selected,
        isTrue,
      );
    }
    for (final (group, label) in choices) {
      final chip = choice(group, label);
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }
    expect(repository.settings.responsiveLayout.playbackSplitStyles, {
      PlaybackSplitPage.video: PlaybackSplitStyle.below,
      PlaybackSplitPage.pgc: PlaybackSplitStyle.automatic,
      PlaybackSplitPage.live: PlaybackSplitStyle.below,
    });
    for (final (group, label) in choices) {
      expect(tester.widget<ChoiceChip>(choice(group, label)).selected, isTrue);
    }
    final right = choice('Trang trực tiếp kiểu bố cục trái và phải', 'Thông tin bên phải');
    await tester.ensureVisible(right);
    await tester.pumpAndSettle();
    await tester.tap(right);
    await tester.pumpAndSettle();
    expect(repository.settings.responsiveLayout.playbackSplitStyles, {
      PlaybackSplitPage.video: PlaybackSplitStyle.below,
      PlaybackSplitPage.pgc: PlaybackSplitStyle.automatic,
      PlaybackSplitPage.live: PlaybackSplitStyle.right,
    });
  });

  testWidgets('appearance saves each navigation mode', (tester) async {
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: SettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();
    final barModeGroup = find
        .ancestor(of: find.text('Chế độ thanh điều hướng'), matching: find.byType(Column))
        .first;
    expect(
      tester
          .widget<ChoiceChip>(
            find.descendant(
              of: barModeGroup,
              matching: find.widgetWithText(ChoiceChip, 'Tự động'),
            ),
          )
          .selected,
      isTrue,
    );
    for (final (label, mode) in [
      ('Trang tab đơn', WorkspaceNavigationMode.singlePage),
      ('Trang tab kép', WorkspaceNavigationMode.dualTabs),
      ('Nhiều tab', WorkspaceNavigationMode.multipleTabs),
    ]) {
      await tester.tap(find.widgetWithText(ChoiceChip, label));
      await tester.pumpAndSettle();
      expect(repository.settings.navigationMode, mode);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
            .selected,
        isTrue,
      );
    }
  });
  for (final mode in WorkspaceNavigationMode.values) {
    testWidgets(
      'concurrent playback switch respects ${mode.name} and retains its choice',
      (tester) async {
        final repository = _SettingsRepository()
          ..settings = AppSettings.defaults(navigationMode: mode);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: SettingsScreen(category: SettingsCategory.playback),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final toggle = find.widgetWithText(SwitchListTile, 'Cho phép nhiều tab phát cùng lúc');
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        expect(
          tester.widget<SwitchListTile>(toggle).onChanged != null,
          mode == WorkspaceNavigationMode.multipleTabs,
        );
        final container = ProviderScope.containerOf(
          tester.element(toggle),
          listen: false,
        );
        final controller = container.read(settingsControllerProvider.notifier);
        if (mode != WorkspaceNavigationMode.multipleTabs) {
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(repository.settings.allowConcurrentPlayback, isFalse);
          await controller.setNavigationMode(
            WorkspaceNavigationMode.multipleTabs,
          );
          await tester.pumpAndSettle();
        }
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(repository.settings.allowConcurrentPlayback, isTrue);
        await controller.setNavigationMode(WorkspaceNavigationMode.dualTabs);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).onChanged, isNull);
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        await controller.setNavigationMode(
          WorkspaceNavigationMode.multipleTabs,
        );
        await tester.pumpAndSettle();
        container.invalidate(settingsControllerProvider);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).onChanged, isNotNull);
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final inPlayer in [false, true]) {
    testWidgets(
      'row gap defaults to five and saves zero without a switch (player: $inPlayer)',
      (tester) async {
        final repository = _SettingsRepository();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: inPlayer
                    ? Builder(
                        builder: (context) => ElevatedButton(
                          onPressed: () => showPlayerSettings(context, tab: 1),
                          child: const Text('Cấu hình danmaku'),
                        ),
                      )
                    : const SettingsScreen(category: SettingsCategory.danmaku),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (inPlayer) {
          await tester.tap(find.text('Cấu hình danmaku'));
          await tester.pumpAndSettle();
        }
        final toggle = find.widgetWithText(SwitchListTile, '使用默认弹幕行距');
        final slider = find.descendant(
          of: find.byKey(const ValueKey('danmaku-line-spacing')),
          matching: find.byType(Slider),
        );
        expect(toggle, findsNothing);
        await tester.ensureVisible(slider);
        await tester.pumpAndSettle();
        expect(repository.settings.danmakuLineSpacing, 5);
        expect(tester.widget<Slider>(slider).value, 5);
        expect(tester.widget<Slider>(slider).min, 0);
        final rect = tester.getRect(slider);
        final gesture = await tester.startGesture(
          Offset(rect.left + 24, rect.center.dy),
        );
        await gesture.moveTo(
          Offset(rect.left + rect.width * .4, rect.center.dy),
        );
        await gesture.up();
        await tester.pumpAndSettle();
        final saved = repository.settings.danmakuLineSpacing;
        expect(saved, inExclusiveRange(0, 100));
        if (inPlayer) {
          await tester.tap(findMaterialTooltip('Đóng'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Cấu hình danmaku'));
          await tester.pumpAndSettle();
        } else {
          ProviderScope.containerOf(
            tester.element(slider),
            listen: false,
          ).invalidate(settingsControllerProvider);
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(slider);
        await tester.pumpAndSettle();
        expect(tester.widget<Slider>(slider).value, saved);
        final zeroRect = tester.getRect(slider);
        await tester.tapAt(Offset(zeroRect.left + 24, zeroRect.center.dy));
        await tester.pumpAndSettle();
        expect(repository.settings.danmakuLineSpacing, 0);
        expect(tester.widget<Slider>(slider).value, 0);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('top margin slider saves 4-pixel steps (player: $inPlayer)', (
      tester,
    ) async {
      final repository = _SettingsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: Scaffold(
              body: inPlayer
                  ? Builder(
                      builder: (context) => ElevatedButton(
                        onPressed: () => showPlayerSettings(context, tab: 1),
                        child: const Text('Cấu hình danmaku'),
                      ),
                    )
                  : const SettingsScreen(category: SettingsCategory.danmaku),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (inPlayer) {
        await tester.tap(find.text('Cấu hình danmaku'));
        await tester.pumpAndSettle();
      }
      final slider = find.byWidgetPredicate(
        (widget) => widget is Slider && widget.min == 0 && widget.max == 200,
      );
      await tester.ensureVisible(slider);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(slider).value, 0);
      expect(tester.widget<Slider>(slider).divisions, 50);
      final rect = tester.getRect(slider);
      final gesture = await tester.startGesture(
        Offset(rect.left + 24, rect.center.dy),
      );
      await gesture.moveTo(Offset(rect.left + rect.width * .4, rect.center.dy));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(repository.settings.danmakuTopMargin, inExclusiveRange(0, 200));
      expect(repository.settings.danmakuTopMargin % 4, 0);
      expect(
        tester.widget<Slider>(slider).value,
        repository.settings.danmakuTopMargin,
      );
      if (inPlayer) {
        await tester.tap(findMaterialTooltip('Đóng'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cấu hình danmaku'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(slider);
        await tester.pumpAndSettle();
        expect(
          tester.widget<Slider>(slider).value,
          repository.settings.danmakuTopMargin,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('codec and decoding choices save in a narrow playback page', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 900);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(
            body: SettingsScreen(category: SettingsCategory.playback),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final (label, codec) in const [
      ('H.265 / HEVC', VideoCodecPreference.hevc),
      ('AV1', VideoCodecPreference.av1),
    ]) {
      final choice = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(repository.settings.preferredVideoCodec, codec);
      expect(tester.widget<ChoiceChip>(choice).selected, isTrue);
    }
    final software = find.widgetWithText(ChoiceChip, 'Giải mã phần mềm');
    await tester.ensureVisible(software);
    await tester.pumpAndSettle();
    await tester.tap(software);
    await tester.pumpAndSettle();
    expect(repository.settings.videoDecoding, VideoDecodingPreference.software);
    expect(tester.widget<ChoiceChip>(software).selected, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('featured overlay background slider saves 0–100 percent', (
    tester,
  ) async {
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(
            body: SettingsScreen(category: SettingsCategory.playback),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final slider = find.byWidgetPredicate(
      (widget) => widget is Slider && widget.divisions == 100,
    );
    await tester.ensureVisible(slider);
    final initial = tester.widget<Slider>(slider);
    expect(initial.min, 0);
    expect(initial.max, 100);
    expect(initial.value, 54);
    for (final opacity in [0.0, 100.0]) {
      final control = tester.widget<Slider>(slider);
      control.onChanged!(opacity);
      await tester.pump();
      expect(find.text('精选／上下滑背景不透明度 · ${opacity.toInt()}%'), findsOneWidget);
      control.onChangeEnd!(opacity);
      await tester.pumpAndSettle();
      expect(repository.settings.featuredOverlayBackgroundOpacity, opacity);
      expect(tester.widget<Slider>(slider).value, opacity);
    }
  });

  testWidgets('default volume saves a continuous dragged value', (
    tester,
  ) async {
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(
            body: SettingsScreen(category: SettingsCategory.playback),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final slider = find.byWidgetPredicate(
      (widget) => widget is Slider && widget.divisions == null,
    );
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(slider).divisions, isNull);
    final rect = tester.getRect(slider);
    final gesture = await tester.startGesture(rect.center);
    await gesture.moveTo(Offset(rect.left + rect.width * .38, rect.center.dy));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(repository.settings.defaultVolume, inExclusiveRange(25, 50));
    expect(
      repository.settings.defaultVolume,
      isNot(repository.settings.defaultVolume.roundToDouble()),
    );
    expect(
      tester.widget<Slider>(slider).value,
      repository.settings.defaultVolume,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('cache category exposes persisted image toggle', (tester) async {
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(
            body: SettingsScreen(category: SettingsCategory.cache),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bộ nhớ đệm hình ảnh'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(repository.settings.cacheImages, isFalse);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
  });
  testWidgets(
    'appearance offers the bundled default font and persists system font',
    (tester) async {
      final repository = _SettingsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
          child: const MaterialApp(home: Scaffold(body: SettingsScreen())),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Font Douyin'))
            .selected,
        isTrue,
      );
      expect(find.text('Tự động phát'), findsNothing);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Mặc định hệ thống'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Mặc định hệ thống'));
      await tester.pumpAndSettle();
      expect(repository.settings.font, AppFontPreference.system);
      expect(BiliTheme.light().textTheme.bodyMedium?.fontFamily, 'Douyin Sans');
      expect(BiliTheme.dark().textTheme.bodyMedium?.fontFamily, 'Douyin Sans');
      expect(
        BiliTheme.light(font: repository.settings.font)
            .textTheme
            .bodyMedium
            ?.fontFamily,
        isNot('Douyin Sans'),
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Font Douyin'));
      await tester.pumpAndSettle();
      expect(repository.settings.font, AppFontPreference.douyinSans);
    },
  );
  testWidgets('default playback speed uses fixed choices including 3.0x', (
    tester,
  ) async {
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(
            body: SettingsScreen(category: SettingsCategory.playback),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rate = find.widgetWithText(ChoiceChip, '3.0x');
    await tester.ensureVisible(rate);
    await tester.pumpAndSettle();
    await tester.tap(rate);
    await tester.pumpAndSettle();
    expect(repository.settings.defaultPlaybackRate, 3);
    expect(tester.widget<ChoiceChip>(rate).selected, isTrue);
    expect(find.widgetWithText(ChoiceChip, '1.75x'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('theme choices wrap at large text and still save changes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 900);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final repository = _SettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          builder: AppNoticeHost.builder,
          theme: BiliTheme.light(),
          home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(body: SettingsScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final width in [320.0, 600.0, 1280.0, 400.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpAndSettle();
      final reset = find.byKey(const ValueKey('reset-settings'));
      final export = find.byKey(const ValueKey('export-logs'));
      final strip = find.byKey(const ValueKey('settings-category-strip'));
      for (final button in [reset, export]) {
        final rect = tester.getRect(button);
        expect(button.hitTestable(), findsOneWidget);
        expect(rect.left, greaterThanOrEqualTo(20));
        expect(rect.right, lessThanOrEqualTo(width - 20));
        expect(rect.bottom, lessThanOrEqualTo(tester.getTopLeft(strip).dy));
      }
      expect(tester.getRect(reset).overlaps(tester.getRect(export)), isFalse);
      final title = find.byKey(const ValueKey('settings-page-title'));
      expect(tester.getCenter(reset).dy, tester.getCenter(title).dy);
      expect(tester.getCenter(export).dy, tester.getCenter(title).dy);
      if (width < 1200) {
        expect(findMaterialTooltip('Khôi phục cài đặt mặc định'), findsOneWidget);
        expect(findMaterialTooltip('Xuất nhật ký'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    }
    final darkChoice = find.widgetWithText(ChoiceChip, 'Tối');
    await tester.ensureVisible(darkChoice);
    await tester.pumpAndSettle();
    expect(darkChoice.hitTestable(), findsOneWidget);
    final viewport = tester.getRect(
      find.byKey(const PageStorageKey('settings-appearance')),
    );
    final choice = tester.getRect(darkChoice);
    expect(choice.top, greaterThanOrEqualTo(viewport.top));
    expect(choice.bottom, lessThanOrEqualTo(viewport.bottom));
    await tester.tap(darkChoice);
    await tester.pumpAndSettle();
    expect(repository.settings.theme, AppThemePreference.dark);
    expect(tester.takeException(), isNull);
  });
  testWidgets('failed save rolls back visible preference and shows feedback', (
    tester,
  ) async {
    final repository = _SettingsRepository()..failSave = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          builder: AppNoticeHost.builder,
          home: const Scaffold(body: SettingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final dark = find.widgetWithText(ChoiceChip, 'Tối');
    await tester.ensureVisible(dark);
    await tester.pumpAndSettle();
    await tester.tap(dark);
    await tester.pumpAndSettle();
    expect(repository.settings.theme, AppThemePreference.system);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Theo dõi hệ thống'))
          .selected,
      isTrue,
    );
    expect(find.text('Lưu cài đặt thất bại, vui lòng thử lại'), findsOneWidget);
  });
}

final class _SettingsRepository implements SettingsRepository {
  AppSettings settings = const AppSettings.defaults();
  bool failSave = false;

  @override
  Future<AppSettings> load() async => settings;

  @override
  Future<void> save(AppSettings value) async {
    if (failSave) throw StateError("disk");
    settings = value;
  }
}
