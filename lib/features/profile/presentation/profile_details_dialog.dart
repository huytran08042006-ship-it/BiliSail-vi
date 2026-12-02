import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/app_dialog.dart';
import '../domain/profile_repository.dart';

Future<void> showProfileDetails(
  BuildContext context, {
  required UserProfile profile,
  ProfileSpaceDetails? details,
  String? detailsMessage,
}) => showAppDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Hồ sơ người dùng'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: SelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _Detail(label: 'Biệt danh', value: profile.name),
              _Detail(label: 'UID', value: profile.id.value),
              if (profile.level case final level?)
                _Detail(label: 'Cấp độ', value: 'LV$level'),
              if (profile.vipLabel case final value? when value.isNotEmpty)
                _Detail(label: 'Hội viên', value: value),
              if (profile.verifyDescription case final value?
                  when value.isNotEmpty)
                _Detail(label: 'Xác thực', value: value),
              if (details case final value?) ...[
                if (value.gender.isNotEmpty)
                  _Detail(label: 'Giới tính', value: value.gender),
                if (value.birthday.isNotEmpty)
                  _Detail(label: 'Sinh nhật', value: value.birthday),
              ],
              for (final (label, count) in [
                ('Theo dõi', profile.followingCount),
                ('Người hâm mộ', profile.followerCount),
                ('Lượt thích nhận được', profile.likeCount),
                ('Đăng tải', profile.videoCount),
              ])
                _Detail(label: label, value: '${count ?? '未知'}'),
              _Detail(
                label: 'Giới thiệu',
                value: profile.signature.isEmpty ? 'Chưa có giới thiệu' : profile.signature,
              ),
              if (detailsMessage != null) Text('Thông tin mở rộng: $detailsMessage'),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Đóng'),
      ),
    ],
  ),
);

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Text(value),
      ],
    ),
  );
}
