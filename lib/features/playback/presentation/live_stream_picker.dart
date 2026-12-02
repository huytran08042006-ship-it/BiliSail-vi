import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/ui/app_dialog.dart';
import '../../settings/application/settings_controller.dart';
import '../application/playback_session.dart';
import '../domain/playback_repository.dart';

String liveStreamLabel(LiveStreamPreference preference) => preference.label;

Future<void> showLiveStreamPicker(
  BuildContext context, {
  required PlaybackSession session,
  required PlaybackMedia media,
  required ValueChanged<bool> onMenuChanged,
}) async {
  onMenuChanged(true);
  final theme = Theme.of(Navigator.of(context).context);
  try {
    await showAppDialog<void>(
      context: context,
      builder: (_) => Theme(
        data: theme,
        child: LiveStreamPicker(session: session, media: media),
      ),
    );
  } finally {
    onMenuChanged(false);
  }
}

/// Selection is staged locally: browsing alternatives never interrupts playback.
class LiveStreamPicker extends ConsumerStatefulWidget {
  const LiveStreamPicker({
    super.key,
    required this.session,
    required this.media,
  });
  final PlaybackSession session;
  final PlaybackMedia media;
  @override
  ConsumerState<LiveStreamPicker> createState() => _LiveStreamPickerState();
}

class _LiveStreamPickerState extends ConsumerState<LiveStreamPicker> {
  late final int _generation;
  late LiveStreamPreference _preference = widget.session.liveStreamPreference;
  late int _quality = widget.session.requestedQuality;
  late int _line = widget.session.liveLine;
  bool _remember = true;
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _generation = widget.session.sourceGeneration;
  }

  LivePlaybackStream? get _selected =>
      LivePlaybackStream.select(widget.media.liveStreams, _preference);

  void _selectPreference(LiveStreamPreference preference) {
    setState(() {
      _preference = preference;
      _line = 0;
      final stream = _selected;
      final available = stream?.qualities ?? widget.media.qualities;
      if (_quality != 0 && !available.contains(_quality)) {
        _quality = stream?.quality ?? widget.media.quality;
      }
    });
  }

  Future<void> _apply() async {
    if (_generation != widget.session.sourceGeneration) {
      setState(() => _error = 'Nội dung phát lại đã thay đổi, vui lòng đóng và chọn lại');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_remember) {
        await ref
            .read(settingsControllerProvider.notifier)
            .setLiveStreamPreference(_preference);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Không lưu được tùy chọn, vui lòng thử lại';
        });
      }
      return;
    }
    if (!mounted) return;
    if (_generation != widget.session.sourceGeneration) {
      setState(() {
        _saving = false;
        _error = 'Nội dung phát lại đã thay đổi, vui lòng đóng và chọn lại';
      });
      return;
    }
    Navigator.of(context).pop();
    await widget.session.changeLiveStream(
      _preference,
      quality: _quality,
      line: _line,
    );
  }

  Widget _heading(String number, String title) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Row(
      children: [
        CircleAvatar(
          radius: 12,
          child: Text(number, style: const TextStyle(fontSize: 12)),
        ),
        const SizedBox(width: 8),
        Text(title, style: Theme.of(context).textTheme.titleSmall),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final media = widget.media;
    final selected = _selected;
    final urls = selected?.urls ?? media.video.urls;
    final qualities = {
      0,
      ...?selected?.qualities,
      if (selected == null) ...media.qualities,
      _quality,
    };
    final saved = ref
        .watch(settingsControllerProvider)
        .asData
        ?.value
        .liveStreamPreference;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height - 48,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 12, 4),
              child: Row(
                children: [
                  const Icon(Icons.tune),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Luồng live và đường truyền',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${media.qualityLabels[media.quality] ?? media.quality} hiện tại · ${liveStreamLabel(media.liveStream ?? LiveStreamPreference.automatic)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    _heading('1', 'Độ phân giải'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final quality in qualities)
                          ChoiceChip(
                            label: Text(
                              quality == 0
                                  ? 'Tự động'
                                  : media.qualityLabels[quality] ?? '$quality',
                            ),
                            selected: _quality == quality,
                            onSelected: _saving
                                ? null
                                : (_) => setState(() => _quality = quality),
                          ),
                      ],
                    ),
                    _heading('2', 'Phát trực tiếp'),
                    const Text('H.264 có khả năng tương thích tốt hơn; HEVC / AV1 có thể cố gắng tiết kiệm băng thông và hiệu quả giải mã thực tế tùy thuộc vào thiết bị.'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final preference in [
                          LiveStreamPreference.automatic,
                          ...media.liveStreams
                              .map((stream) => stream.preference)
                              .toSet(),
                        ])
                          ChoiceChip(
                            label: Text(liveStreamLabel(preference)),
                            selected: _preference == preference,
                            onSelected: _saving
                                ? null
                                : (_) => _selectPreference(preference),
                          ),
                      ],
                    ),
                    _heading('3', 'Dòng CDN'),
                    for (var i = 0; i < urls.length; i++)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        selected: _line == i,
                        leading: Icon(
                          _line == i
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                        ),
                        title: Text('Đường truyền trực tiếp ${liveLineLabel(i)}'),
                        subtitle: Text(
                          urls[i].host,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: _saving ? null : () => setState(() => _line = i),
                      ),
                    const Divider(),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ghi nhớ tùy chọn phát trực tiếp'),
                      subtitle: Text(
                        saved == null || saved.isAutomatic
                            ? 'Phòng mới sẽ được ưu tiên sử dụng tổ hợp đã chọn; chúng sẽ tự động rơi trở lại nếu thiếu.'
                            : 'Đã lưu: ${liveStreamLabel(saved)}',
                      ),
                      value: _remember,
                      onChanged: _saving
                          ? null
                          : (value) => setState(() => _remember = value),
                    ),
                    const Text('Chỉ các giao thức, định dạng và mã hóa được lưu. Độ rõ ràng tuân theo các cài đặt mặc định độc lập và các dòng CDN được cung cấp trực tiếp cho từng phòng.'),
                    if (_error case final error?)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          error,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 24, 16),
              child: Row(
                children: [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () =>
                              _selectPreference(LiveStreamPreference.automatic),
                    child: const Text('Khôi phục tự động'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _saving ? null : _apply,
                    child: Text(_saving ? 'Đang lưu…' : 'Ứng dụng'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
