import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/app_icon.dart';
import '../../../shared/ui/app_notice.dart';
import '../application/settings_controller.dart';

final class AppIconSettings extends ConsumerStatefulWidget {
  const AppIconSettings({super.key, required this.value});
  final AppIconPreference value;

  @override
  ConsumerState<AppIconSettings> createState() => _AppIconSettingsState();
}

final class _AppIconSettingsState extends ConsumerState<AppIconSettings> {
  bool _saving = false;

  Future<void> _select(AppIconPreference icon) async {
    setState(() => _saving = true);
    try {
      await ref.read(settingsControllerProvider.notifier).setAppIcon(icon);
    } catch (_) {
      if (mounted) showAppNotice(context, 'Chuyển đổi biểu tượng ứng dụng không thành công, vui lòng thử lại');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final surface = ref.watch(appIconServiceProvider).surface;
    if (surface == AppIconSurface.unsupported) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Biểu tượng ứng dụng'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final icon in AppIconPreference.values)
                ChoiceChip(
                  // Chip avatars receive a selection scrim and checkmark.
                  // Keep the icon preview outside that animated overlay.
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(icon.asset, width: 28, height: 28),
                      const SizedBox(width: 8),
                      Text(icon.label),
                    ],
                  ),
                  selected: widget.value == icon,
                  onSelected: _saving ? null : (_) => _select(icon),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(switch (surface) {
            AppIconSurface.launcher => 'Chuyển đổi biểu tượng khởi động máy tính để bàn. Hệ thống có thể hiển thị lời nhắc và có thể mất một lúc để màn hình làm mới.',
            AppIconSurface.window =>
              defaultTargetPlatform == TargetPlatform.windows
                  ? 'Chuyển đổi biểu tượng cửa sổ; EXE/MSI đồng bộ hóa thanh tác vụ đang chạy và mục menu bắt đầu hiện có. Màn hình thanh tác vụ MSIX được hệ thống xác định và menu bắt đầu cũng như các biểu tượng cố định hiện có vẫn còn nguyên. Các phím tắt khác không thay đổi.'
                  : 'Chuyển biểu tượng cửa sổ đang chạy và hiển thị thanh tác vụ do hệ thống xác định. Các gói cài đặt, các phím tắt hiện có và các biểu tượng được ghim vẫn được giữ nguyên.',
            AppIconSurface.dock => 'Chuyển đổi biểu tượng Dock đang chạy và nó sẽ được áp dụng lại sau khi khởi động lại. Các biểu tượng Finder và Launchpad vẫn được giữ nguyên.',
            AppIconSurface.unsupported => '',
          }, style: Theme.of(context).textTheme.bodySmall),
          if (ref.read(settingsControllerProvider.notifier).iconRestoreFailed)
            const Text('Khôi phục biểu tượng cuối cùng không thành công, vui lòng chọn lại biểu tượng.'),
        ],
      ),
    );
  }
}
