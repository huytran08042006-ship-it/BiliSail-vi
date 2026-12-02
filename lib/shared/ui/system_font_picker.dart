import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_dialog.dart';
import '../../features/settings/application/system_fonts_controller.dart';

final class SystemFontPicker extends ConsumerWidget {
  const SystemFontPicker({
    super.key,
    required this.family,
    required this.onSelected,
  });
  final String? family;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(systemFontCatalogProvider).supported) {
      return const Text('Nền tảng này hiện không cung cấp danh sách các phông chữ được cài đặt. Bạn có thể sử dụng phông chữ tích hợp hoặc mặc định của hệ thống.');
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(family == null ? 'Chọn phông chữ hệ thống' : 'Phông chữ hệ thống: $family'),
      subtitle: const Text('Tìm kiếm và xem trước từ các phông chữ đã cài đặt'),
      trailing: const Icon(Icons.font_download_outlined),
      onTap: () async {
        final selected = await showAppDialog<String>(
          context: context,
          builder: (_) => _SystemFontDialog(selected: family),
        );
        if (context.mounted && selected != null) onSelected(selected);
      },
    );
  }
}

final class _SystemFontDialog extends ConsumerStatefulWidget {
  const _SystemFontDialog({required this.selected});
  final String? selected;
  @override
  ConsumerState<_SystemFontDialog> createState() => _SystemFontDialogState();
}

final class _SystemFontDialogState extends ConsumerState<_SystemFontDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Chọn phông chữ hệ thống'),
    content: SizedBox(
      width: 520,
      height: 440,
      child: Column(
        children: [
          TextField(
            decoration: const InputDecoration(
              labelText: 'Tìm kiếm phông chữ',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (value) => setState(() => _query = value.toLowerCase()),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ref
                .watch(systemFontFamiliesProvider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => const Center(child: Text('Không đọc được phông chữ hệ thống, vui lòng làm mới và thử lại')),
                  data: (families) {
                    final matches = families
                        .where(
                          (name) => name.toLowerCase().contains(_query.trim()),
                        )
                        .toList();
                    return Column(
                      children: [
                        if (widget.selected != null &&
                            !families.contains(widget.selected))
                          const Text('Phông chữ đã chọn hiện không có sẵn và văn bản sẽ được hệ thống hiển thị. Nó có thể được chọn lại.'),
                        Expanded(
                          child: matches.isEmpty
                              ? const Center(child: Text('Không có phông chữ hệ thống phù hợp'))
                              : ListView.builder(
                                  itemCount: matches.length,
                                  itemBuilder: (context, index) {
                                    final family = matches[index];
                                    return ListTile(
                                      title: Text(family),
                                      subtitle: Text(
                                        'BiliSail · Aa 0123456789',
                                        style: TextStyle(fontFamily: family),
                                      ),
                                      trailing: family == widget.selected
                                          ? const Icon(Icons.check)
                                          : null,
                                      onTap: () =>
                                          Navigator.pop(context, family),
                                    );
                                  },
                                ),
                        ),
                      ],
                    );
                  },
                ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => ref.invalidate(systemFontFamiliesProvider),
        child: const Text('Làm mới danh sách phông chữ'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
    ],
  );
}
