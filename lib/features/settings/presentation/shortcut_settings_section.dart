import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/app_dialog.dart';
import '../../../core/input/input_stroke.dart';
import '../../../core/input/shortcut_dispatcher.dart';
import '../../../core/presentation/input_scope.dart';
import '../../../core/presentation/workspace_activity.dart';
import '../../../shared/ui/app_notice.dart';

import '../domain/shortcut_settings.dart';
import '../../../core/presentation/keyboard_shortcuts.dart';
import '../../../domain/playback_rates.dart';

class ShortcutSettingsSection extends StatelessWidget {
  const ShortcutSettingsSection({
    super.key,
    required this.settings,
    required this.save,
  });
  final ShortcutSettings settings;
  final Future<void> Function(ShortcutSettings) save;
  static const _pageActions = [
    ShortcutAction.closeTab,
    ShortcutAction.newTab,
    ShortcutAction.nextTab,
    ShortcutAction.previousTab,
    ShortcutAction.refresh,
    ShortcutAction.toggleSidebar,
    ShortcutAction.returnToBrowser,
    ShortcutAction.switchPlaybackWindow,
    ShortcutAction.toggleMaximized,
    ShortcutAction.bossKey,
    ShortcutAction.previousPlayback,
    ShortcutAction.nextPlayback,
  ];
  Future<void> _save(BuildContext context, ShortcutSettings value) async {
    try {
      await save(value);
    } catch (_) {
      if (context.mounted) showAppNotice(context, 'Lưu cài đặt thất bại, vui lòng thử lại');
    }
  }

  Future<void> _edit(BuildContext context, ShortcutAction action) async {
    await showAppDialog<ShortcutSettings>(
      context: context,
      builder: (_) =>
          _ShortcutEditor(settings: settings, action: action, save: save),
    );
    // The editor persists before closing so a failed write retains its draft.
  }

  Widget _binding(BuildContext context, ShortcutAction action) {
    final keys = settings.keysFor(action);
    final label = keys.isEmpty
        ? 'Không bị ràng buộc'
        : keys
              .map(
                (key) => shortcutLabel(
                  key,
                  useAppleLabels: settings.useAppleDefaults,
                ),
              )
              .join(' / ');
    final usesMacLogoutKey =
        action == ShortcutAction.bossKey &&
        settings.useAppleDefaults &&
        keys.contains('Shift+Meta+Q');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(action.label),
      subtitle: Text(usesMacLogoutKey ? '$label\nNó giống như phím tắt đăng xuất macOS và có thể thay đổi được.' : label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Chỉnh sửa phím tắt',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _edit(context, action),
          ),
          Switch(
            value: settings.isEnabled(action),
            onChanged: (value) =>
                _save(context, settings.withActionEnabled(action, value)),
          ),
        ],
      ),
      onTap: () => _edit(context, action),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: const Text('Kích hoạt phím tắt'),
        subtitle: const Text(
          'Các phím tắt có hiệu lực trong cửa sổ ứng dụng. Việc chỉnh sửa được giữ nguyên trong khi gõ; Các tổ hợp phím chuyển tab, phím bên hoặc tổ hợp đóng Ctrl/Command được ràng buộc rõ ràng vẫn hoạt động trên các tab. Cửa sổ bật lên sẽ cô lập lớp dưới cùng; hoạt động hình ảnh không bị ảnh hưởng bởi công tắc chính.',
        ),
        value: settings.enabled,
        onChanged: (value) => _save(context, settings.withEnabled(value)),
      ),
      for (final issue in settings.issues) Text(issue),
      const _ShortcutDiagnostics(),
      const ListTile(contentPadding: EdgeInsets.zero, title: Text('Tab và trang')),
      for (final action in _pageActions.where(settings.supportsAction))
        _binding(context, action),
      const ListTile(contentPadding: EdgeInsets.zero, title: Text('Điều khiển phát lại')),
      _ShortcutSlider(
        label: 'Độ dài bước tiến/lùi (giây)',
        value: settings.seekSeconds.toDouble(),
        min: 1,
        max: 90,
        divisions: 89,
        save: (value) =>
            _save(context, settings.withPlayback(seekSeconds: value.round())),
      ),
      _ShortcutSlider(
        label: 'Độ trễ kích hoạt nhấn lâu (mili giây)',
        value: settings.holdDelayMs.toDouble(),
        min: 200,
        max: 1500,
        divisions: 26,
        save: (value) =>
            _save(context, settings.withPlayback(holdDelayMs: value.round())),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Nhấn và giữ để tăng tốc độ tạm thời gấp đôi'),
        subtitle: const Text('Chạm và giữ màn hình video hoặc nhấn và giữ phím tua đi nhanh rồi thả ra để khôi phục tốc độ ban đầu.'),
        trailing: DropdownButton<double>(
          value: settings.holdRate,
          items: [
            for (final rate in PlaybackRates.values.where((rate) => rate > 1))
              DropdownMenuItem(value: rate, child: Text('${rate}x')),
          ],
          onChanged: (rate) {
            if (rate != null) {
              _save(context, settings.withPlayback(holdRate: rate));
            }
          },
        ),
      ),
      for (final action in ShortcutAction.values.where(
        (action) =>
            settings.supportsAction(action) && !_pageActions.contains(action),
      ))
        _binding(context, action),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () => _save(
            context,
            ShortcutSettings.defaults(
              useAppleDefaults: settings.useAppleDefaults,
              desktopShortcuts: settings.desktopShortcuts,
            ),
          ),
          child: const Text('Khôi phục các phím tắt mặc định'),
        ),
      ),
    ],
  );
}

class _ShortcutSlider extends StatefulWidget {
  const _ShortcutSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.save,
  });
  final String label;
  final double value, min, max;
  final int divisions;
  final ValueChanged<double> save;
  @override
  State<_ShortcutSlider> createState() => _ShortcutSliderState();
}

class _ShortcutSliderState extends State<_ShortcutSlider> {
  double? _drag;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '${widget.label}：${(_drag ?? widget.value).toStringAsFixed(widget.max <= 3 ? 2 : 0)}',
      ),
      Slider(
        value: _drag ?? widget.value,
        min: widget.min,
        max: widget.max,
        divisions: widget.divisions,
        onChanged: (value) => setState(() => _drag = value),
        onChangeEnd: (value) {
          setState(() => _drag = null);
          widget.save(value);
        },
      ),
    ],
  );
}

class _ShortcutEditor extends StatefulWidget {
  const _ShortcutEditor({
    required this.settings,
    required this.action,
    required this.save,
  });
  final Future<void> Function(ShortcutSettings) save;
  final ShortcutSettings settings;
  final ShortcutAction action;
  @override
  State<_ShortcutEditor> createState() => _ShortcutEditorState();
}

class _ShortcutEditorState extends State<_ShortcutEditor> {
  late final TextEditingController _text = TextEditingController(
    text: widget.settings.keysFor(widget.action).join(', '),
  );
  String? _error;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _record() async {
    final key = await showAppDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _ShortcutRecorder(),
    );
    if (mounted && key != null) {
      _text.text = key;
      setState(() => _error = null);
    }
  }

  Future<void> _submit() async {
    final raw = _text.text
        .split(',')
        .map((key) => key.trim())
        .where((key) => key.isNotEmpty);
    final parsed = raw.map(ShortcutSettings.canonicalKey).toList();
    if (parsed.any((key) => key == null)) {
      setState(() => _error = 'Tên khóa không hợp lệ, chẳng hạn như Dấu cách, Ctrl+K, Command+K, MouseBack');
      return;
    }
    final candidate = widget.settings.withKeys(
      widget.action,
      parsed.whereType<String>().toSet().toList(),
    );
    if (candidate.conflict != null) {
      setState(() => _error = candidate.conflict);
      return;
    }
    try {
      await widget.save(candidate);
      if (mounted) Navigator.pop(context, candidate);
    } catch (_) {
      if (mounted) setState(() => _error = 'Không lưu được cài đặt, vui lòng thử lại; vị trí chủ chốt hiện tại vẫn chưa có hiệu lực.');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.action.label),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nhập tên khóa và phân tách nhiều khóa bằng dấu phẩy; để trống để hủy liên kết. Các nút chuột bên là MouseBack/MouseForward và nút ghi cũng có thể được sử dụng.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Phím tắt',
                hintText: widget.settings.useAppleDefaults
                    ? 'Ví dụ: Command+W, MouseBack'
                    : 'Ví dụ Ctrl+W, MouseBack',
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
            TextButton.icon(
              onPressed: _record,
              icon: const Icon(Icons.keyboard),
              label: const Text('Ghi lại tổ hợp phím'),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Lưu')),
    ],
  );
}

class _ShortcutRecorder extends StatefulWidget {
  const _ShortcutRecorder();
  @override
  State<_ShortcutRecorder> createState() => _ShortcutRecorderState();
}

class _ShortcutRecorderState extends State<_ShortcutRecorder> {
  ShortcutDispatcher<Object>? _dispatcher;
  String? _candidate, _identity;
  FutureOr<CommandOutcome> _capture(InputStroke stroke) {
    if (stroke.phase == InputPhase.down &&
        stroke.chord != null &&
        _candidate == null) {
      _candidate = stroke.chord.toString();
      _identity = stroke.identity;
      setState(() {});
    }
    if (stroke.phase == InputPhase.up && stroke.identity == _identity) {
      Navigator.pop(context, _candidate);
    }
    return CommandOutcome.completed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dispatcher = InputScope.of<Object>(context)?.dispatcher;
    _dispatcher?.recording = _capture;
  }

  @override
  void dispose() {
    if (_dispatcher?.recording == _capture) _dispatcher?.recording = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nhấn nút bên bàn phím hoặc chuột'),
    content: Text(
      _candidate == null
          ? 'Nhấn phím bàn phím hoặc nút bên chuột. Hỗ trợ tổ hợp phím Ctrl/Alt/Shift/Meta; các phím bên có thể được ghi lại trong toàn bộ khu vực ứng dụng khách.'
          : '$_candidate đã được nhận dạng và quá trình ghi được hoàn tất sau khi nhả nút.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
    ],
  );
}

class _ShortcutDiagnostics extends StatefulWidget {
  const _ShortcutDiagnostics();
  @override
  State<_ShortcutDiagnostics> createState() => _ShortcutDiagnosticsState();
}

class _ShortcutDiagnosticsState extends State<_ShortcutDiagnostics> {
  ShortcutDispatcher<Object>? _input;
  Timer? _poll;
  bool _enabled = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _input = InputScope.of<Object>(context)?.dispatcher;
    if (!WorkspaceActivity.isActive(context)) _stop();
  }

  void _stop() {
    _poll?.cancel();
    _poll = null;
    _enabled = false;
    _input?.diagnosticsEnabled = false;
    _input?.diagnostics.clear();
  }

  void _toggle(bool value) {
    if (!value) {
      setState(_stop);
      return;
    }
    _enabled = true;
    _input?.diagnosticsEnabled = true;
    _poll = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
    setState(() {});
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Chẩn đoán phím tắt (lần chạy này)'),
        subtitle: const Text('Tối đa 256 kết quả đầu vào và phân phối được giữ lại. Ô nhập chỉ ghi lý do bảo vệ và sẽ bị xóa sau khi đóng.'),
        value: _enabled,
        onChanged: _input == null ? null : _toggle,
      ),
      if (_enabled) ...[
        Text('${_input?.diagnostics.length ?? 0} đã bị bắt'),
        for (final entry
            in (_input?.diagnostics.reversed.take(8) ?? <InputTrace<Object>>[]))
          Text(
            '#${entry.sequence} ${(entry.elapsedMicros ?? 0) ~/ 1000}ms ${entry.device.name} ${entry.phase.name} '
            '${entry.chord ?? "Bảo vệ khi nhập"} ${entry.fallback ? "Dự phòng vật lý" : "Khớp logic"} → '
            '${entry.result.command ?? ""} ${entry.result.reason.name} '
            '${entry.result.scope?.name ?? ""} ${entry.result.ownerGeneration ?? ""}'
            '${entry.logicalKeyId == null ? "" : " logical=${entry.logicalKeyId} physical=${entry.physicalKeyId}"}'
            '${entry.buttons == null ? "" : " buttons=${entry.buttons}"}',
          ),
      ],
    ],
  );
}
