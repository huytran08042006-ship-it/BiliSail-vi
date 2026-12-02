import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/ui/app_dialog.dart';
import '../../../shared/ui/playback_rate_options_setting.dart';
import '../../../shared/ui/danmaku_settings_controls.dart';
import '../../../shared/ui/android_audio_output_settings.dart';
import '../../../shared/ui/player_controls_mode_setting.dart';
import '../../../shared/ui/system_font_picker.dart';
import '../../settings/application/settings_controller.dart';
import '../../settings/domain/app_settings.dart';
import '../application/playback_session.dart';
import 'player_information_tab.dart';

Future<void> showPlayerSettings(
  BuildContext context, {
  int tab = 0,
  PlaybackSession? session,
}) => showAppDialog<void>(
  context: context,
  builder: (_) => _PlayerSettingsDialog(tab: tab, session: session),
);

class _PlayerSettingsDialog extends ConsumerStatefulWidget {
  const _PlayerSettingsDialog({required this.tab, this.session});
  final int tab;
  final PlaybackSession? session;
  @override
  ConsumerState<_PlayerSettingsDialog> createState() =>
      _PlayerSettingsDialogState();
}

class _PlayerSettingsDialogState extends ConsumerState<_PlayerSettingsDialog> {
  String? _error;
  Future<void> _update(AppSettings Function(AppSettings) change) async {
    try {
      await ref.read(settingsControllerProvider.notifier).update(change);
      if (mounted && _error != null) setState(() => _error = null);
    } catch (_) {
      if (mounted) setState(() => _error = 'Lưu cài đặt thất bại, vui lòng thử lại');
    }
  }

  Widget _switch(
    String label,
    bool value,
    AppSettings Function(AppSettings, bool) change,
  ) => SwitchListTile(
    title: Text(label),
    value: value,
    onChanged: (value) =>
        unawaited(_update((current) => change(current, value))),
  );
  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    AppSettings Function(AppSettings, double) change, {
    String? suffix,
    Key? key,
    int? divisions,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Text('$label  ${suffix ?? value.toStringAsFixed(2)}'),
      ),
      Slider(
        key: key,
        value: value.clamp(min, max),
        min: min,
        max: max,
        divisions: divisions,
        onChanged: (value) =>
            unawaited(_update((current) => change(current, value))),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider).asData?.value;
    if (settings == null) {
      return const Dialog(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ),
      );
    }
    final s = settings;
    return DefaultTabController(
      length: 5,
      initialIndex: widget.tab,
      child: Dialog(
        child: SizedBox(
          width: 540,
          height: 570,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('Cài đặt trình phát', style: TextStyle(fontSize: 18)),
                    ),
                    IconButton(
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  Tab(text: 'Phát'),
                  Tab(text: 'Danmaku'),
                  Tab(text: 'Phụ đề'),
                  Tab(text: 'Trợ lý tua nhanh'),
                  Tab(text: 'Thông tin phát lại thời gian thực'),
                ],
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Expanded(
                child: TabBarView(
                  children: [
                    ListView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: PlayerControlsModeSetting(
                            value: s.playerControlsMode,
                            onChanged: (mode) => unawaited(
                              _update(
                                (c) => c.copyWith(playerControlsMode: mode),
                              ),
                            ),
                          ),
                        ),
                        _switch(
                          'Tự động phát',
                          s.autoPlay,
                          (c, v) => c.copyWith(autoPlay: v),
                        ),
                        SwitchListTile(
                          title: const Text('Tự động bỏ qua phần ghi công mở đầu/kết thúc chính thức'),
                          subtitle: const Text(
                            'Áp dụng cho các bộ phim truyền hình dành cho người hâm mộ, các tác phẩm quốc gia và phim truyền hình. Khi trợ lý trên không tự động bỏ qua phần đầu/cuối của phim, phạm vi chính thức sẽ được sử dụng trước, còn nếu thiếu thì dữ liệu trên không sẽ được sử dụng.',
                          ),
                          value: s.autoSkipPgcIntroOutro,
                          onChanged: (v) => unawaited(
                            _update(
                              (c) => c.copyWith(autoSkipPgcIntroOutro: v),
                            ),
                          ),
                        ),
                        ListTile(
                          title: const Text('Chế độ phát'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Trang nổi bật luôn quay vòng qua một tập duy nhất.'),
                              DropdownButton<PlaybackMode>(
                                isExpanded: true,
                                value: s.playbackMode,
                                items: [
                                  for (final mode in PlaybackMode.values)
                                    DropdownMenuItem(
                                      value: mode,
                                      child: Text(mode.label),
                                    ),
                                ],
                                onChanged: (mode) {
                                  if (mode != null) {
                                    unawaited(
                                      _update(
                                        (c) => c.copyWith(playbackMode: mode),
                                      ),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                        _switch(
                          'Thu nhỏ video bằng hai ngón tay (0,75–2x)',
                          s.playerShrinkVideo,
                          (c, v) => c.copyWith(playerShrinkVideo: v),
                        ),
                        _switch(
                          'Vuốt ở giữa để chuyển sang toàn màn hình',
                          s.playerFullscreenGesture,
                          (c, v) => c.copyWith(playerFullscreenGesture: v),
                        ),
                        _switch(
                          'Đảo ngược cử chỉ toàn màn hình',
                          s.playerFullscreenGestureReverse,
                          (c, v) =>
                              c.copyWith(playerFullscreenGestureReverse: v),
                        ),
                        _switch(
                          'Trượt để điều chỉnh độ sáng và âm lượng (độ sáng bên trái, âm lượng bên phải)',
                          s.fullscreenSwipeControls,
                          (c, v) => c.copyWith(fullscreenSwipeControls: v),
                        ),
                        _switch(
                          'Hiển thị thanh tiến trình dưới cùng khi ẩn điều khiển',
                          s.showCollapsedProgress,
                          (c, v) => c.copyWith(showCollapsedProgress: v),
                        ),
                        _switch(
                          'Ghi nhớ tiến trình phát lại (ưu tiên cục bộ, bổ sung trên đám mây)',
                          s.resumePlayback,
                          (c, v) => c.copyWith(resumePlayback: v),
                        ),
                        _switch(
                          'Thanh tiến trình năng lượng cao (không hiển thị khi có chương)',
                          s.highEnergyProgressEnabled,
                          (c, v) => c.copyWith(highEnergyProgressEnabled: v),
                        ),
                        ListTile(
                          title: const Text('Độ phân giải mặc định của video'),
                          subtitle: DropdownButton<int>(
                            isExpanded: true,
                            value: s.preferredQuality,
                            items: [
                              for (final q in AppSettings.supportedQualities)
                                DropdownMenuItem(
                                  value: q,
                                  child: Text(videoQualityLabel(q)),
                                ),
                            ],
                            onChanged: (q) {
                              if (q != null) {
                                unawaited(
                                  _update(
                                    (c) => c.copyWith(preferredQuality: q),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        ListTile(
                          title: const Text('Định nghĩa mặc định phát sóng trực tiếp'),
                          subtitle: DropdownButton<int>(
                            key: const ValueKey('preferred-live-quality'),
                            isExpanded: true,
                            value: s.preferredLiveQuality,
                            items: [
                              for (final option
                                  in AppSettings.liveQualityOptions.entries)
                                DropdownMenuItem(
                                  value: option.key,
                                  child: Text(option.value),
                                ),
                            ],
                            onChanged: (quality) {
                              if (quality != null) {
                                unawaited(
                                  _update(
                                    (c) => c.copyWith(
                                      preferredLiveQuality: quality,
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            'Dùng cho các phòng phát sóng trực tiếp mới mở; độ phân giải được máy chủ tự động chọn và các quyền cũng như hạn chế về nguồn trực tiếp vẫn được áp dụng. Việc lựa chọn thủ công phòng phát sóng trực tiếp hiện tại vẫn không thay đổi.',
                          ),
                        ),
                        ListTile(
                          title: const Text('Tùy chọn phát trực tiếp'),
                          subtitle: Text(s.liveStreamPreference.label),
                          trailing: s.liveStreamPreference.isAutomatic
                              ? null
                              : TextButton(
                                  onPressed: () => _update(
                                    (c) => c.copyWith(
                                      liveStreamPreference:
                                          LiveStreamPreference.automatic,
                                    ),
                                  ),
                                  child: const Text('Khôi phục tự động'),
                                ),
                        ),
                        ListTile(
                          title: const Text('Ưu tiên chất lượng âm thanh'),
                          subtitle: DropdownButton<AudioQualityPreference>(
                            key: const ValueKey('preferred-audio-quality'),
                            isExpanded: true,
                            value: s.preferredAudioQuality,
                            items: [
                              for (final quality
                                  in AudioQualityPreference.values)
                                DropdownMenuItem(
                                  value: quality,
                                  child: Text(quality.label),
                                ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                _update(
                                  (c) =>
                                      c.copyWith(preferredAudioQuality: value),
                                );
                              }
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: PlaybackRateOptionsSetting(
                            rates: s.playbackRates,
                            onChanged: ref
                                .read(settingsControllerProvider.notifier)
                                .setPlaybackRates,
                          ),
                        ),
                        ListTile(
                          title: const Text('Tốc độ gấp đôi mặc định'),
                          subtitle: DropdownButton<double>(
                            isExpanded: true,
                            value: s.defaultPlaybackRate,
                            items: [
                              for (final rate in s.playbackRates)
                                DropdownMenuItem(
                                  value: rate,
                                  child: Text('${rate}x'),
                                ),
                            ],
                            onChanged: (rate) {
                              if (rate != null) {
                                unawaited(
                                  _update(
                                    (c) =>
                                        c.copyWith(defaultPlaybackRate: rate),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        if (defaultTargetPlatform == TargetPlatform.android)
                          AndroidAudioOutputSettings(
                            value: s.androidAudioOutput,
                            onDriver: (driver) => unawaited(
                              _update(
                                (c) => c.copyWith(
                                  androidAudioOutput: (
                                    driver: driver,
                                    mode: c.androidAudioOutput.mode,
                                  ),
                                ),
                              ),
                            ),
                            onMode: (mode) => unawaited(
                              _update(
                                (c) => c.copyWith(
                                  androidAudioOutput: (
                                    driver: c.androidAudioOutput.driver,
                                    mode: mode,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ListTile(
                          title: const Text('Cân bằng âm lượng'),
                          subtitle: DropdownButton<AudioNormalizationMode>(
                            key: const ValueKey('player-audio-normalization'),
                            isExpanded: true,
                            value: s.audioNormalization,
                            items: [
                              for (final mode in AudioNormalizationMode.values)
                                DropdownMenuItem(
                                  value: mode,
                                  child: Text(mode.label),
                                ),
                            ],
                            onChanged: (mode) {
                              if (mode != null) {
                                unawaited(
                                  _update(
                                    (c) => c.copyWith(audioNormalization: mode),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            'Áp dụng cho video và phim thông thường, nó sẽ có hiệu lực ngay sau khi chuyển đổi. Tiêu chuẩn phù hợp để xem hàng ngày, Âm lượng động cao thấp hơn và phù hợp với môi trường yên tĩnh; duy trì âm thanh gốc khi không có dữ liệu âm lượng hợp lệ.',
                          ),
                        ),
                        _slider(
                          'Âm lượng mặc định',
                          s.defaultVolume,
                          0,
                          100,
                          (c, v) => c.copyWith(defaultVolume: v),
                          suffix: '${s.defaultVolume.round()}%',
                        ),
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'Định nghĩa mặc định, tự động phát và tiếp tục được sử dụng cho nội dung theo yêu cầu mới mở. Chương trình phát sóng sẽ tự động bắt đầu khi vào phòng phát sóng trực tiếp mới. Tốc độ và âm lượng được điều chỉnh trên trang phát lại sẽ được kế thừa cho các lần phát lại tiếp theo trong lần chạy này và các giá trị mặc định sẽ được sử dụng sau khi khởi động lại. Khi không được điều chỉnh trên trang phát lại, việc sửa đổi giá trị mặc định cũng sẽ được áp dụng cho lần phát lại hiện tại.',
                          ),
                        ),
                      ],
                    ),
                    ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        DanmakuSettingsControls(
                          settings: s,
                          save: (change) async {
                            await ref
                                .read(settingsControllerProvider.notifier)
                                .update(change);
                          },
                        ),
                      ],
                    ),
                    ListView(
                      children: [
                        _switch(
                          'Phụ đề được bật theo mặc định',
                          s.subtitlesEnabled,
                          (c, v) => c.copyWith(subtitlesEnabled: v),
                        ),
                        ListTile(
                          title: const Text('Phông chữ phụ đề'),
                          subtitle: DropdownButton<SubtitleFontPreference>(
                            isExpanded: true,
                            value: s.subtitleFont,
                            items: [
                              for (final entry in {
                                SubtitleFontPreference.interface: 'Theo dõi phông chữ giao diện',
                                SubtitleFontPreference.system: 'Mặc định hệ thống',
                                SubtitleFontPreference.harmonyOsSans:
                                    'HarmonyOS Sans',
                                SubtitleFontPreference.douyinSans: 'Font Douyin',
                                if (s.subtitleFont ==
                                    SubtitleFontPreference.installed)
                                  SubtitleFontPreference.installed: 'Phông chữ được cài đặt',
                              }.entries)
                                DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ),
                            ],
                            onChanged: (font) {
                              if (font == null) return;
                              unawaited(
                                _update((c) => c.copyWith(subtitleFont: font)),
                              );
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: SystemFontPicker(
                            family:
                                s.subtitleFont ==
                                    SubtitleFontPreference.installed
                                ? s.subtitleSystemFontFamily
                                : null,
                            onSelected: (family) => unawaited(
                              _update(
                                (c) => c.copyWith(
                                  subtitleFont:
                                      SubtitleFontPreference.installed,
                                  subtitleSystemFontFamily: family,
                                ),
                              ),
                            ),
                          ),
                        ),
                        _slider(
                          'Kích thước phông chữ phụ đề',
                          s.subtitleFontScale,
                          .5,
                          2,
                          (c, v) => c.copyWith(subtitleFontScale: v),
                        ),
                        _slider(
                          'Nền trong suốt',
                          s.subtitleBackgroundOpacity,
                          0,
                          1,
                          (c, v) => c.copyWith(subtitleBackgroundOpacity: v),
                        ),
                        _slider(
                          'Khoảng cách đáy',
                          s.subtitleBottomPadding,
                          0,
                          240,
                          (c, v) => c.copyWith(subtitleBottomPadding: v),
                          suffix: '${s.subtitleBottomPadding.round()} px',
                        ),
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('Khi có sẵn phụ đề, phụ đề đầu tiên sẽ tự động được chọn; thanh điều khiển có thể chuyển đổi ngôn ngữ hoặc đóng chúng.'),
                        ),
                      ],
                    ),
                    ListView(
                      children: [
                        ListTile(
                          title: const Text('Bỏ qua chế độ'),
                          subtitle: DropdownButton<SponsorBlockMode>(
                            isExpanded: true,
                            value: s.sponsorBlockMode,
                            items: const [
                              DropdownMenuItem(
                                value: SponsorBlockMode.disabled,
                                child: Text('Đóng'),
                              ),
                              DropdownMenuItem(
                                value: SponsorBlockMode.manual,
                                child: Text('Nhắc nhở và bỏ qua thủ công'),
                              ),
                              DropdownMenuItem(
                                value: SponsorBlockMode.automatic,
                                child: Text('Tự động bỏ qua'),
                              ),
                            ],
                            onChanged: (mode) {
                              if (mode != null) {
                                unawaited(
                                  _update(
                                    (c) => c.copyWith(sponsorBlockMode: mode),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        _slider(
                          'Khoảng cách dưới cùng của nút bỏ qua',
                          s.sponsorBlockBottomPadding,
                          0,
                          240,
                          (c, v) => c.copyWith(sponsorBlockBottomPadding: v),
                          suffix: '${s.sponsorBlockBottomPadding.round()} px',
                        ),
                        for (final category
                            in AppSettings.supportedSponsorCategories)
                          CheckboxListTile(
                            title: Text(sponsorLabel(category)),
                            value: s.sponsorBlockCategories.contains(category),
                            onChanged: (enabled) => unawaited(
                              _update(
                                (c) => c.copyWith(
                                  sponsorBlockCategories: enabled == true
                                      ? {
                                          ...c.sponsorBlockCategories,
                                          category,
                                        }.toList()
                                      : c.sponsorBlockCategories
                                            .where((v) => v != category)
                                            .toList(),
                                ),
                              ),
                            ),
                          ),
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'Sau khi mở, hãy truy vấn bsbsb.top để tìm đoạn cộng đồng của BV/CID hiện tại. Cookie tài khoản không được chuyển, thời gian bỏ qua không được báo cáo và các đoạn không được gửi. Khi bạn xem lại các clip bị bỏ qua theo cách thủ công, chúng sẽ không tự động bỏ qua nhiều lần.',
                          ),
                        ),
                      ],
                    ),
                    PlayerInformationTab(session: widget.session),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String sponsorLabel(String category) => switch (category) {
  'sponsor' => 'Quảng cáo tài trợ',
  'intro' => 'Đoạn mở đầu',
  'outro' => 'Đoạn kết thúc',
  'selfpromo' => 'Tự quảng bá',
  'interaction' => 'Nhắc tương tác',
  'preview' => 'Trailer',
  _ => category,
};
