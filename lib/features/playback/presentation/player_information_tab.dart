import 'dart:async';

import 'package:bili_player/bili_player.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../shared/ui/app_notice.dart';
import '../application/playback_information_controller.dart';
import '../application/playback_session.dart';

class PlayerInformationTab extends StatefulWidget {
  const PlayerInformationTab({super.key, this.session});

  final PlaybackSession? session;

  @override
  State<PlayerInformationTab> createState() => _PlayerInformationTabState();
}

class _PlayerInformationTabState extends State<PlayerInformationTab>
    with WidgetsBindingObserver {
  PlaybackInformationController? _information;
  TabController? _tabs;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground = switch (WidgetsBinding.instance.lifecycleState) {
      null || AppLifecycleState.resumed => true,
      _ => false,
    };
    _bindSession();
  }

  void _bindSession() {
    final session = widget.session;
    _information = session == null
        ? null
        : PlaybackInformationController(session);
  }

  @override
  void didUpdateWidget(PlayerInformationTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      _information?.dispose();
      _bindSession();
      _updateSampling();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tabs = DefaultTabController.maybeOf(context);
    if (_tabs != tabs) {
      _tabs?.removeListener(_updateSampling);
      _tabs = tabs;
      _tabs?.addListener(_updateSampling);
    }
    _updateSampling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _updateSampling();
  }

  void _updateSampling() {
    if (_foreground && (_tabs == null || _tabs?.index == 4)) {
      _information?.start();
    } else {
      _information?.stop();
    }
  }

  Future<void> _copyInformation(String text) async {
    var message = 'Thông tin trò phát đã được sao chép';
    try {
      await Clipboard.setData(ClipboardData(text: text))
          .timeout(const Duration(seconds: 3));
    } on PlatformException {
      message = 'Sao chép thất bại, vui lòng thử lại';
    } on MissingPluginException {
      message = 'Sao chép thất bại, vui lòng thử lại';
    } on TimeoutException {
      message = 'Sao chép thất bại, vui lòng thử lại';
    }
    if (mounted) showAppNotice(context, message);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabs?.removeListener(_updateSampling);
    _information?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final information = _information;
    if (information == null) return const Center(child: Text('Hiện tại không có phiên phát lại'));
    return ValueListenableBuilder<PlaybackInformation?>(
      valueListenable: information,
      builder: (context, info, _) {
        if (info == null) return const Center(child: Text('Đang chờ thông tin phát lại…'));
        final snapshot = info.snapshot;
        final native = info.native;
        final diagnostics = native?.diagnostics;
        final dimensions = snapshot.videoDimensions;
        final bufferAhead = snapshot.buffered - snapshot.position;
        final summary = info.hasSource ? 'Được làm mới khoảng mỗi giây · Các thông số không được cung cấp sẽ được hiển thị dưới dạng —' : 'Hiện tại không có phương tiện nào được tải';
        const notes =
            'Tốc độ khung hình là ước tính của người phát; tốc độ bộ đệm không phải là tổng tốc độ mạng. Sự khác biệt giữa âm thanh và video là đồng hồ âm thanh trừ đi đồng hồ video và giá trị dương cho biết âm thanh đang dẫn đầu. Số lượng khung hình bị rớt được đặt lại khi nguồn phương tiện được xây dựng lại.';
        final sections = <(String, List<(String, String)>)>[
          (
            'Trạng thái phát',
            [
              ('Phát phụ trợ', native?.backend ?? '—'),
              ('Trạng thái', _phase(snapshot.phase)),
              ('Ý định phát', snapshot.desiredPlaying ? 'Phát' : 'Tạm dừng'),
              ('Loại phương tiện truyền thông', info.sourceType),
              ('Chế độ phát', info.audioOnly ? 'Nghe video' : 'Âm thanh và video'),
              ('Độ phân giải hiện tại', info.quality),
              ('Vị trí phát', _time(snapshot.position)),
              ('Thời lượng truyền thông', info.isLive ? 'Live' : _time(snapshot.duration)),
              ('Phát tốc độ gấp đôi', '${snapshot.rate.toStringAsFixed(2)}×'),
              ('Âm lượng trình phát', '${snapshot.volume.toStringAsFixed(0)}%'),
              (
                'Đệm/nhảy',
                '${_yes(snapshot.isBuffering)} / ${_yes(snapshot.isSeeking)}',
              ),
            ],
          ),
          (
            'Video và đầu ra',
            [
              (
                'Mã hóa video',
                native?.videoCodec ??
                    diagnostics?.videoCodec ??
                    info.videoCodec ??
                    '—',
              ),
              (
                'Giải pháp cứng thực tế',
                switch (native?.hardwareDecoder) {
                  'no' => 'Giải mã phần mềm',
                  final decoder? => decoder,
                  null => '—',
                },
              ),
              (
                'Kích thước giải mã',
                _dimensions(diagnostics?.videoWidth, diagnostics?.videoHeight),
              ),
              ('Kích thước hiển thị', _dimensions(dimensions?.width, dimensions?.height)),
              (
                'Kích thước đầu ra',
                _dimensions(
                  diagnostics?.outputWidth,
                  diagnostics?.outputHeight,
                ),
              ),
              ('Tốc độ khung hình nguồn', _number(native?.sourceFps, ' fps')),
              ('Tốc độ khung hình đầu ra của bộ lọc (ước tính)', _number(native?.outputFps, ' fps')),
              ('Tốc độ bit của video (thời gian thực)', _bitrate(native?.videoBitrate)),
              (
                'Tốc độ bit video (danh nghĩa)',
                _nominalBitrate(
                  info.videoBandwidth,
                  native?.videoNominalBitrate,
                ),
              ),
              ('Định dạng pixel', native?.pixelFormat ?? '—'),
              ('Giải mã cứng định dạng pixel cơ bản', native?.hardwarePixelFormat ?? '—'),
              ('Ma trận màu', native?.colorMatrix ?? '—'),
              ('Phạm vi màu', native?.colorLevels ?? '—'),
              ('Gam màu cơ bản', native?.colorPrimaries ?? '—'),
              ('Hàm truyền', native?.transferFunction ?? '—'),
              ('Đầu ra video', native?.videoOutput ?? '—'),
              (
                'Giải mã/đầu ra video',
                '${_optionalYes(diagnostics?.hasDecodedVideo)} / ${_optionalYes(diagnostics?.hasVideoOutput)}',
              ),
            ],
          ),
          (
            'Âm thanh',
            [
              (
                'Mã hóa âm thanh',
                native?.audioCodec ??
                    diagnostics?.audioCodec ??
                    info.audioCodec ??
                    '—',
              ),
              ('Tốc độ bit âm thanh (thời gian thực)', _bitrate(native?.audioBitrate)),
              (
                'Tốc độ bit âm thanh (danh nghĩa)',
                _nominalBitrate(
                  info.audioBandwidth,
                  native?.audioNominalBitrate,
                ),
              ),
              (
                'Tốc độ lấy mẫu',
                diagnostics?.audioSampleRate == null
                    ? '—'
                    : '${diagnostics?.audioSampleRate} Hz',
              ),
              ('Số lượng kênh', diagnostics?.audioChannels?.toString() ?? '—'),
              ('Tăng cân bằng', _number(native?.audioGainDb, ' dB')),
              if (native?.requestedAudioDriver case final driver?)
                ('Yêu cầu đầu ra âm thanh', driver.label),
              ('Đầu ra âm thanh', native?.audioOutput ?? '—'),
              if (native?.requestedOpenSlMode case final mode?) ...[
                ('Chế độ yêu cầu OpenSL ES', mode.label),
                (
                  'Chế độ thực tế OpenSL ES',
                  native?.actualOpenSlMode?.label ??
                      (native?.audioOutput == null ||
                              native?.audioOutput == 'opensles'
                          ? '—'
                          : 'Không áp dụng'),
                ),
              ],
              if (native case PlayerPlaybackInformation(
                audioDecoder: final decoder?,
              ))
                (native.encodedAudioOutput ? 'Bộ xử lý âm thanh' : 'Bộ giải mã âm thanh', decoder),
              if (native?.atmosSource == true)
                ('Định dạng bản nhạc âm thanh', 'Dolby Atmos（Dolby Digital Plus）'),
              if (native?.audioOutputFormat case final format?)
                ('Định dạng đầu ra âm thanh', format),
              if (native?.encodedAudioOutput == true)
                (
                  'Truyền âm thanh',
                  native?.audioOutput == 'apple-joc'
                      ? 'Kết xuất hệ thống Apple JOC'
                      : 'Truyền tải trong suốt luồng mã nén',
                )
              else
                ('Giải mã âm thanh', _optionalYes(diagnostics?.hasDecodedAudio)),
            ],
          ),
          (
            'Bộ nhớ đệm và đồng bộ hóa',
            [
              ('Đệm để', _time(snapshot.buffered)),
              (
                'Bộ đệm chuyển tiếp (tiến trình phát lại)',
                _time(
                  bufferAhead < Duration.zero ? Duration.zero : bufferAhead,
                ),
              ),
              ('Thời lượng bộ nhớ đệm gốc', _number(native?.cacheSeconds, ' s')),
              ('Kích thước bộ đệm chuyển tiếp', _bytes(native?.cacheBytes?.toDouble())),
              (
                'Tốc độ đọc bộ đệm',
                native?.cacheSpeed == null
                    ? '—'
                    : '${_bytes(native?.cacheSpeed)}/s',
              ),
              (
                'Sự khác biệt về âm thanh và hình ảnh (A-V)',
                _number(switch (native?.avSyncSeconds) {
                  final seconds? => seconds * 1000,
                  null => null,
                }, ' ms'),
              ),
              ('Đồng hồ âm thanh', _number(native?.audioPositionSeconds, ' s')),
              ('Đồng hồ video', _number(native?.videoPositionSeconds, ' s')),
              ('Mất khung đầu ra (tích lũy)', native?.frameDrops?.toString() ?? '—'),
              ('Mất khung giải mã (tích lũy)', native?.decoderDrops?.toString() ?? '—'),
            ],
          ),
        ];
        final text = [
          'Thông tin phát lại thời gian thực',
          summary,
          for (final (title, rows) in sections) ...[
            '',
            title,
            for (final (label, value) in rows) '$label：$value',
          ],
          '',
          notes,
        ].join('\n');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(summary, style: Theme.of(context).textTheme.bodySmall),
                  TextButton.icon(
                    onPressed: () => _copyInformation(text),
                    icon: const Icon(Icons.copy_outlined),
                    label: const Text('Sao chép tất cả thông tin'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: const PageStorageKey('player-information-scroll'),
                padding: const EdgeInsets.all(16),
                children: [
                  for (final (title, rows) in sections)
                    _section(context, title, rows),
                  Text(notes, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _section(
    BuildContext context,
    String title,
    List<(String, String)> rows,
  ) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final labelWidget = Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall,
                );
                final valueWidget = Text(value, softWrap: true);
                if (constraints.maxWidth < 300) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      labelWidget,
                      const SizedBox(height: 2),
                      valueWidget,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 170, child: labelWidget),
                    Expanded(child: valueWidget),
                  ],
                );
              },
            ),
          ),
      ],
    ),
  );
}

String _yes(bool value) => value ? 'Có' : 'Không';
String _optionalYes(bool? value) => value == null ? '—' : _yes(value);
String _number(double? value, String unit) =>
    value == null || !value.isFinite ? '—' : '${value.toStringAsFixed(2)}$unit';
String _dimensions(int? width, int? height) =>
    width == null || height == null || width <= 0 || height <= 0
    ? '—'
    : '$width × $height';
String _time(Duration duration) {
  final seconds = duration.inSeconds.clamp(0, 1 << 53);
  String pad(int value) => value.toString().padLeft(2, '0');
  return '${pad(seconds ~/ 3600)}:${pad(seconds ~/ 60 % 60)}:${pad(seconds % 60)}';
}

String _nominalBitrate(int? bandwidth, double? native) => _bitrate(
  bandwidth != null && bandwidth > 0 ? bandwidth.toDouble() : native,
);
String _bitrate(double? value) => value == null || value <= 0
    ? '—'
    : value >= 1000000
    ? _number(value / 1000000, ' Mbps')
    : _number(value / 1000, ' kbps');
String _bytes(double? value) => value == null || !value.isFinite
    ? '—'
    : value >= 1048576
    ? _number(value / 1048576, ' MiB')
    : _number(value / 1024, ' KiB');
String _phase(PlaybackPhase phase) => switch (phase) {
  PlaybackPhase.idle => 'Miễn phí',
  PlaybackPhase.opening => 'Đang tải',
  PlaybackPhase.ready => 'Sẵn sàng',
  PlaybackPhase.playing => 'Đang phát',
  PlaybackPhase.paused => 'Bị đình chỉ',
  PlaybackPhase.buffering => 'Đang đệm',
  PlaybackPhase.ended => 'Đã kết thúc',
  PlaybackPhase.failed => 'Phát không thành công',
  PlaybackPhase.disposed => 'Đã đóng',
};
