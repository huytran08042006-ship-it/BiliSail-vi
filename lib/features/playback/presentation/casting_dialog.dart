import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/ui/app_dialog.dart';
import '../application/casting_controller.dart';
import '../application/playback_session.dart';
import '../domain/casting.dart';

Future<void> showCastingDialog(BuildContext context, PlaybackSession session) =>
    showAppDialog<void>(
      context: context,
      builder: (_) => _CastingHost(session: session),
    );

class _CastingHost extends ConsumerStatefulWidget {
  const _CastingHost({required this.session});
  final PlaybackSession session;
  @override
  ConsumerState<_CastingHost> createState() => _CastingHostState();
}

class _CastingHostState extends ConsumerState<_CastingHost> {
  CastingController? _controller;
  @override
  void initState() {
    super.initState();
    final session = widget.session;
    final request = castRequestFor(session);
    if (request == null) return;
    final generation = session.sourceGeneration;
    final epoch = session.sessionEpoch();
    _controller = CastingController(
      request: request,
      title: session.title,
      mediaRepository: ref.read(castMediaRepositoryProvider),
      deviceRepository: ref.read(castDeviceRepositoryFactoryProvider)(),
      source: session,
      isCurrent: () =>
          session.sourceGeneration == generation &&
          session.sessionEpoch() == epoch &&
          castRequestFor(session) != null,
      pauseLocal: session.pause,
      trackLifetime: ref.read(castLifetimeTrackerProvider),
    );
    unawaited(_controller!.search());
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (_controller) {
    final controller? => CastingDialog(controller: controller),
    null => AlertDialog(
      title: const Text('Chiếu lên TV'),
      content: const Text('Nội dung hiện tại không hỗ trợ ghi lại màn hình.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Đóng'),
        ),
      ],
    ),
  };
}

class CastingDialog extends StatelessWidget {
  const CastingDialog({super.key, required this.controller});
  final CastingController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      final devices = controller.devices;
      final selected = controller.selected;
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
                child: Row(
                  children: [
                    Icon(Icons.cast_rounded, color: colors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Chiếu lên TV',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tìm kiếm lại',
                      onPressed: controller.searching || controller.invalidated
                          ? null
                          : controller.search,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                    IconButton(
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              if (controller.searching || controller.busy)
                const LinearProgressIndicator(minHeight: 2),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Vui lòng kết nối TV và máy với cùng một mạng LAN và bật chức năng phản chiếu DLNA của TV.',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      if (devices.any(
                            (device) => device.bilibiliService != null,
                          ) ||
                          selected?.bilibiliService != null) ...[
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Danmaku truyền hình (thử nghiệm)'),
                          subtitle: const Text('TV thu được video, chặn và tiếp quản chương trình phát sóng. Bạn cần truyền lại màn hình sau khi chuyển đổi.'),
                          value: controller.televisionDanmaku,
                          onChanged: controller.busy || controller.invalidated
                              ? null
                              : controller.setTelevisionDanmaku,
                        ),
                        if (controller.needsReconnect && selected != null)
                          OutlinedButton.icon(
                            onPressed: controller.busy || controller.invalidated
                                ? null
                                : () => unawaited(controller.connect(selected)),
                            icon: const Icon(Icons.cast_rounded),
                            label: const Text('Truyền lại theo cài đặt hiện tại'),
                          ),
                        const SizedBox(height: 8),
                      ],
                      if (selected != null) ...[
                        Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  selected.name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  controller.transport ==
                                          CastingTransport.paused
                                      ? 'Quá trình ghi màn hình bị tạm dừng'
                                      : 'Đúc',
                                  style: TextStyle(color: colors.primary),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    FilledButton.tonalIcon(
                                      onPressed:
                                          controller.busy ||
                                              controller.invalidated
                                          ? null
                                          : () => controller.control(
                                              controller.transport ==
                                                      CastingTransport.playing
                                                  ? CastCommand.pause
                                                  : CastCommand.play,
                                            ),
                                      icon: Icon(
                                        controller.transport ==
                                                CastingTransport.playing
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                      ),
                                      label: Text(
                                        controller.transport ==
                                                CastingTransport.playing
                                            ? 'Tạm dừng'
                                            : 'Tiếp tục',
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed:
                                          controller.busy ||
                                              controller.invalidated
                                          ? null
                                          : () => controller.control(
                                              CastCommand.stop,
                                            ),
                                      icon: const Icon(Icons.stop_rounded),
                                      label: const Text('Dừng truyền'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Text(
                        controller.searching ? 'Đang tìm kiếm thiết bị…' : 'Thiết bị có sẵn',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      if (devices.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            controller.searching
                                ? 'Đang tìm TV hoặc đầu đĩa ở gần'
                                : 'Không tìm thấy thiết bị nào, vui lòng kiểm tra công tắc phản chiếu màn hình TV và tìm kiếm lại.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                        ),
                      for (final device in devices)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(
                              Icons.tv_rounded,
                              color: selected?.id == device.id
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                            title: Text(device.name),
                            subtitle: Text(device.controlUri.host),
                            trailing: selected?.id == device.id
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    color: colors.primary,
                                  )
                                : const Icon(Icons.chevron_right_rounded),
                            enabled:
                                !controller.busy && !controller.invalidated,
                            onTap: () => unawaited(controller.connect(device)),
                          ),
                        ),
                      if (controller.message case final message?)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            message,
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        'Phát lại tương thích được sử dụng theo mặc định. Sau khi kết nối thành công, thiết bị sẽ tạm dừng; TV sẽ tiếp tục phát sau khi đóng bảng điều khiển, bảng này có thể được điều khiển bằng điều khiển từ xa của TV.',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
