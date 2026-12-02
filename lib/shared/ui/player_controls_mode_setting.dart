import 'package:material_ui/material_ui.dart';

import '../../features/settings/domain/app_settings.dart';

class PlayerControlsModeSetting extends StatelessWidget {
  const PlayerControlsModeSetting({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final PlayerControlsMode value;
  final ValueChanged<PlayerControlsMode> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Tương tác điều khiển người phát'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final mode in PlayerControlsMode.values)
              ChoiceChip(
                label: Text(mode == PlayerControlsMode.click ? 'Nhấp chuột' : 'Bảng tin'),
                selected: value == mode,
                onSelected: (_) => onChanged(mode),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          value == PlayerControlsMode.click
              ? 'Nhấp vào màn hình để chuyển đổi màn hình điều khiển và ẩn. Bộ hẹn giờ sẽ được đặt lại sau khi chuột di chuyển trong trình phát hoặc thao tác điều khiển. Nó sẽ tự động mờ đi sau 5 giây không hoạt động. Vẫn hiển thị khi di chuột qua điều khiển, kéo, nhập hoặc mở menu và khởi động lại khi hoàn tất.'
              : 'Điều khiển mờ dần khi chuột được di chuyển vào hoặc ra và mờ dần khi chuột đứng yên trong 2,5 giây hoặc di chuyển ra khỏi màn hình. Giữ màn hình hiển thị khi di chuột qua điều khiển và khởi động lại khi điều khiển được di chuyển ra xa. Bấm vào màn hình video để phát/tạm dừng; nhấp vào màn hình phát sóng trực tiếp để không tạm dừng hoặc chuyển đổi điều khiển.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}
