import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/media_cdn.dart';
import '../../../shared/ui/app_dialog.dart';
import '../application/cdn_speed_test_controller.dart';
import '../application/settings_controller.dart';

final class CdnSettingsTile extends ConsumerWidget {
  const CdnSettingsTile({super.key, required this.preference});
  final MediaCdnPreference preference;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    key: const ValueKey('cdn-settings'),
    contentPadding: EdgeInsets.zero,
    title: const Text('CDN video'),
    subtitle: Text('Hiện tại: ${preference.label} · Click để chọn và đo tốc độ'),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => showAppDialog<void>(
      context: context,
      builder: (context) => const CdnSettingsDialog(),
    ),
  );
}

final class CdnSettingsDialog extends ConsumerStatefulWidget {
  const CdnSettingsDialog({super.key});

  @override
  ConsumerState<CdnSettingsDialog> createState() => _CdnSettingsDialogState();
}

final class _CdnSettingsDialogState extends ConsumerState<CdnSettingsDialog> {
  late final CdnSpeedTestController _controller;
  bool _saving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(cdnSpeedTestControllerProvider.notifier);
    Future.microtask(() {
      if (mounted) unawaited(_controller.start());
    });
  }

  @override
  void dispose() {
    _controller.cancel();
    super.dispose();
  }

  Future<void> _select(MediaCdnPreference? value) async {
    if (_saving || value == null) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref.read(settingsControllerProvider.notifier).setMediaCdn(value);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = 'Lưu cài đặt thất bại, vui lòng thử lại';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cdnSpeedTestControllerProvider);
    final selected = ref
        .watch(settingsControllerProvider)
        .asData
        ?.value
        .mediaCdn;
    final completed = state.results.values
        .where(
          (result) =>
              result.measurement != null ||
              !['Đang chờ đo tốc độ', 'Đang đo tốc độ…'].contains(result.message),
        )
        .length;
    return AlertDialog(
      title: const Text('Đường CDN và đo tốc độ'),
      content: SizedBox(
        width: 480,
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Tự động đo tốc độ sau khi mở rộng sẽ tiêu tốn một lượng nhỏ dữ liệu. Mỗi địa chỉ có thể đọc tối đa 1 MiB và kết quả chỉ mang tính chất tham khảo; lựa chọn sẽ có hiệu lực vào lần tiếp theo nguồn phát lại được tải.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            Text(
              state.message ??
                  'Đang đo tốc độ $completed/${MediaCdnPreference.values.length}',
              key: const ValueKey('cdn-speed-status'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_saveError case final message?)
              Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: RadioGroup<MediaCdnPreference>(
                groupValue: selected,
                onChanged: _select,
                child: ListView.builder(
                  key: const ValueKey('cdn-options'),
                  itemCount: MediaCdnPreference.values.length,
                  itemBuilder: (context, index) {
                    final option = MediaCdnPreference.values[index];
                    final result = state.results[option];
                    final measurement = result?.measurement;
                    return RadioListTile<MediaCdnPreference>(
                      key: ValueKey('cdn-option-${option.name}'),
                      value: option,
                      enabled: !_saving,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(option.label),
                      subtitle: Text(
                        measurement == null
                            ? result?.message ?? 'Đang chờ đo tốc độ'
                            : '${measurement.mebibytesPerSecond.toStringAsFixed(2)} MiB/s · ${measurement.host}',
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: state.running
              ? _controller.stop
              : () => unawaited(_controller.start()),
          child: Text(state.running ? 'Dừng đo tốc độ' : 'Kiểm tra lại tốc độ'),
        ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}
