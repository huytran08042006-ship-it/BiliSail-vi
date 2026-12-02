import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../domain/responsive_layout_settings.dart';
import '../../../shared/ui/app_dialog.dart';
import 'video_grid_breakpoint_editor.dart';

class ResponsiveLayoutSettingsControls extends StatelessWidget {
  const ResponsiveLayoutSettingsControls({
    super.key,
    required this.settings,
    required this.onVideoGridChanged,
    required this.onNavigationChanged,
    required this.onPlaybackChanged,
  });

  final ResponsiveLayoutSettings settings;
  final Future<void> Function(List<int>?) onVideoGridChanged;
  final Future<void> Function(int, int) onNavigationChanged;
  final Future<void> Function(int) onPlaybackChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Ngưỡng số cột thẻ video'),
        subtitle: Text(
          settings.videoGridMinWidths == null
              ? 'Quy tắc mặc định: 2 cột 300, 3 cột 492, 4 cột 1100 trở lên'
              : 'Tùy chỉnh: 2 cột ${settings.videoGridMinWidths?[0]},'
                    '3 cột ${settings.videoGridMinWidths?[1]},'
                    '4 cột bắt đầu từ ${settings.videoGridMinWidths?[2]}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showAppDialog<void>(
          context: context,
          builder: (_) => _BreakpointDialog(
            title: 'Ngưỡng số cột thẻ video',
            description:
                'Kéo thanh trượt để đặt độ rộng tối thiểu cho các cột 2–12, tùy theo độ rộng lưới sau thanh bên và lề.'
                'Trang chủ, tìm kiếm và lịch sử được đồng bộ hóa để có hiệu lực; khi phóng to kích thước phông chữ tiêu đề, ngưỡng này sẽ tăng lên hàng năm và các quy tắc ban đầu được sử dụng khi khôi phục về mặc định.',
            labels: [
              for (var columns = 2; columns <= 12; columns++) 'Danh sách $columns',
            ],
            initial:
                settings.videoGridMinWidths ??
                ResponsiveLayoutSettings.defaultVideoGridMinWidths,
            defaults: ResponsiveLayoutSettings.defaultVideoGridMinWidths,
            useDefaultRules: settings.videoGridMinWidths == null,
            grid: true,
            onSave: onVideoGridChanged,
          ),
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Ngưỡng chuyển đổi tự động của thanh điều hướng'),
        subtitle: Text(
          'Thanh bên ${settings.navigationBarBreakpoint}, thanh bên hoàn chỉnh ${settings.sidebarExpandedWidth} bắt đầu từ các pixel logic',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showAppDialog<void>(
          context: context,
          builder: (_) => _BreakpointDialog(
            title: 'Ngưỡng chuyển đổi tự động của thanh điều hướng',
            description: 'Điều chỉnh theo chiều rộng có sẵn của cửa sổ trong vùng an toàn. Ngưỡng đầu tiên kiểm soát việc chuyển đổi giữa thanh dưới cùng và thanh bên khi chế độ thanh điều hướng là "Tự động"; ngưỡng thứ hai kiểm soát việc mở rộng toàn bộ thanh bên khi kiểu thanh bên là "Có chiều rộng cửa sổ". Việc bảo vệ thanh phía dưới màn hình nhỏ của điện thoại di động vẫn còn hiệu lực.',
            labels: const ['Thanh dưới cùng → Thanh bên', 'Thanh bên → Thanh bên đầy đủ'],
            initial: [
              settings.navigationBarBreakpoint,
              settings.sidebarExpandedWidth,
            ],
            defaults: const [600, 1600],
            minimums: const [320, 600],
            onSave: (values) =>
                onNavigationChanged(values?[0] ?? 600, values?[1] ?? 1600),
          ),
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Ngưỡng bố cục trang trái và phải'),
        subtitle: Text('Pixel logic ${settings.playbackSideBySideWidth} (được chia sẻ giữa video, phim, truyền hình và các phòng phát sóng trực tiếp)'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showAppDialog<void>(
          context: context,
          builder: (_) => _BreakpointDialog(
            title: 'Ngưỡng bố cục trang trái và phải',
            description: 'Khi chiều rộng có sẵn của trang phát lại đạt đến giá trị này, bố cục bên trái và bên phải sẽ được sử dụng, nếu không thì bố cục trên cùng và dưới cùng sẽ được sử dụng.',
            labels: const ['Chiều rộng bố cục bên trái và bên phải'],
            initial: [settings.playbackSideBySideWidth],
            defaults: const [1000],
            onSave: (values) => onPlaybackChanged(values?.first ?? 1000),
          ),
        ),
      ),
    ],
  );
}

class _BreakpointDialog extends StatefulWidget {
  const _BreakpointDialog({
    required this.title,
    required this.description,
    required this.labels,
    required this.initial,
    required this.defaults,
    required this.onSave,
    this.grid = false,
    this.useDefaultRules = false,
    this.minimums,
  });

  final String title, description;
  final List<String> labels;
  final List<int> initial, defaults;
  final bool grid, useDefaultRules;
  final List<int>? minimums;
  final Future<void> Function(List<int>?) onSave;

  @override
  State<_BreakpointDialog> createState() => _BreakpointDialogState();
}

class _BreakpointDialogState extends State<_BreakpointDialog> {
  final _form = GlobalKey<FormState>();
  late final _controllers = [
    if (!widget.grid)
      for (final value in widget.initial) TextEditingController(text: '$value'),
  ];
  late List<int> _gridValues = [...widget.initial];
  var _gridResetRevision = 0;
  late bool _useDefaultRules = widget.useDefaultRules;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    final values = widget.grid
        ? _gridValues
        : [for (final controller in _controllers) int.parse(controller.text)];
    if (widget.grid && !ResponsiveLayoutSettings.validVideoGridWidths(values)) {
      setState(() => _error = 'Số cột càng cao thì ngưỡng chuyển đổi càng lớn');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(widget.grid && _useDefaultRules ? null : values);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => _error = 'Lưu cài đặt thất bại, vui lòng thử lại');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: SizedBox(
        width: widget.grid ? 560 : 420,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.description),
              const SizedBox(height: 16),
              if (widget.grid)
                IgnorePointer(
                  ignoring: _saving,
                  child: ExcludeFocus(
                    excluding: _saving,
                    child: VideoGridBreakpointEditor(
                      key: ValueKey(_gridResetRevision),
                      values: _gridValues,
                      onChanged: (values) => setState(() {
                        _gridValues = values;
                        _useDefaultRules = false;
                        _error = null;
                      }),
                    ),
                  ),
                ),
              for (var i = 0; i < _controllers.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    key: ValueKey('layout-breakpoint-$i'),
                    controller: _controllers[i],
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: widget.labels[i],
                      suffixText: 'Pixel logic',
                      helperText: 'Phạm vi ${widget.minimums?[i] ?? 600}–6000',
                    ),
                    onChanged: (_) => setState(() {
                      _useDefaultRules = false;
                      _error = null;
                    }),
                    validator: (text) {
                      final value = int.tryParse(text ?? '');
                      final minimum = widget.minimums?[i] ?? 600;
                      const maximum = 6000;
                      return value == null || value < minimum || value > maximum
                          ? 'Vui lòng nhập một số nguyên trong khoảng từ $minimum–$maximum'
                          : null;
                    },
                  ),
                ),
              if (_error case final error?)
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () => setState(() {
                  _form.currentState?.reset();
                  _gridValues = [...widget.defaults];
                  _gridResetRevision++;
                  for (var i = 0; i < _controllers.length; i++) {
                    _controllers[i].text = '${widget.defaults[i]}';
                  }
                  _useDefaultRules = true;
                  _error = null;
                }),
          child: const Text('Khôi phục mặc định'),
        ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Đang lưu…' : 'Lưu'),
        ),
      ],
    ),
  );
}
