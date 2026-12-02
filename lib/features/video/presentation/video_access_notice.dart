import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/external_links.dart';
import '../../../domain/video.dart';
import '../../../shared/ui/app_notice.dart';
import '../../../shared/ui/video_access_badge.dart';

class VideoAccessNotice extends ConsumerWidget {
  const VideoAccessNotice({super.key, required this.video});

  final VideoSummary video;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = video.access;
    if (access.kind == VideoAccessKind.normal) return const SizedBox.shrink();
    final text = access.canWatch == true
        ? 'Tài khoản hiện tại đã nhận được quyền xem và nội dung phát lại phải được máy chủ trả về.'
        : access.kind == VideoAccessKind.chargingExclusive
        ? 'Việc xem toàn bộ yêu cầu kích hoạt mức sạc do UP master chỉ định. Nếu nó đã được kích hoạt, vui lòng đăng nhập vào tài khoản tương ứng; để kích hoạt hoặc dùng thử, hãy truy cập trang web chính thức.'
        : 'Cần mua để xem đầy đủ. Nếu bạn đã mua, vui lòng đăng nhập vào tài khoản tương ứng; để mua hoặc dùng thử, hãy truy cập trang web chính thức.';
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              VideoAccessBadge(access: access),
              TextButton.icon(
                key: const ValueKey('video-access-official'),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Tới Bilibili'),
                onPressed: () async {
                  try {
                    final opened = await ref.read(externalLinkOpenerProvider)(
                      Uri.https('www.bilibili.com', '/video/${video.id.value}'),
                    );
                    if (!opened && context.mounted) {
                      showAppNotice(context, 'Không mở được trang chính thức');
                    }
                  } on Exception {
                    if (context.mounted) showAppNotice(context, 'Không mở được trang chính thức');
                  }
                },
              ),
            ],
          ),
          Text(text, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
