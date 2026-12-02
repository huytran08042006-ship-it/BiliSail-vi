import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:bili_danmaku/bili_danmaku.dart';

// Ordinary RGB presets from the reference palette; retain the original three
// non-white choices so existing session selections remain directly available.
const _colors = [
  (0xffffff, 'Trắng'),
  (0xfe0302, 'Màu đỏ'),
  (0xff7204, 'Trái cam'),
  (0xffaa02, 'Hổ phách'),
  (0xffd302, 'Vàng vàng'),
  (0xffff00, 'Màu vàng'),
  (0xa0ee00, 'Màu vàng-xanh'),
  (0x00cd00, 'Màu xanh lá cây'),
  (0x019899, 'Lục lam'),
  (0x4266be, 'Màu chàm'),
  (0x89d5ff, 'Xanh nhạt'),
  (0xcc0273, 'Hoa hồng đỏ'),
  (0x222222, 'Màu xám đen'),
  (0x9b9b9b, 'Màu xám'),
  (0xff6699, 'Màu hồng'),
  (0xffd700, 'Vàng'),
  (0x00a1d6, 'Màu xanh'),
];
const _modes = [(1, 'Cuộn'), (5, 'Trên cùng'), (4, 'Đáy')];

final class DanmakuSendStylePanel extends StatefulWidget {
  const DanmakuSendStylePanel({
    super.key,
    required this.initialStyle,
    required this.onApply,
    required this.onCancel,
    this.canSendColorful = false,
  });
  final ({int mode, int color, bool colorful}) initialStyle;
  final ValueChanged<({int mode, int color, bool colorful})> onApply;
  final VoidCallback onCancel;
  final bool canSendColorful;
  @override
  State<DanmakuSendStylePanel> createState() => _DanmakuSendStylePanelState();
}

final class _DanmakuSendStylePanelState extends State<DanmakuSendStylePanel> {
  late int _mode = widget.initialStyle.mode;
  late int _color = widget.initialStyle.color;
  late bool _colorful = widget.initialStyle.colorful;
  late bool _custom = !_colorful && !_colors.any((entry) => entry.$1 == _color);
  late final _hex = TextEditingController(text: _hexValue);
  bool _valid = true;
  String get _hexValue =>
      _color.toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _setColor(int color) {
    setState(() {
      _color = color;
      _colorful = false;
      _valid = true;
      _hex.value = TextEditingValue(
        text: _hexValue,
        selection: TextSelection.collapsed(offset: 6),
      );
    });
  }

  void _apply() {
    if (_valid && (!_colorful || widget.canSendColorful)) {
      widget.onApply((mode: _mode, color: _color, colorful: _colorful));
    }
  }

  Widget _swatch(int rgb, String label) {
    final color = Color(0xff000000 | rgb);
    final selected = !_colorful && _color == rgb;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '$label，#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}',
      selected: selected,
      button: true,
      onTap: () => _setColor(rgb),
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          excludeFromSemantics: true,
          key: ValueKey(
            'danmaku-send-color-${rgb.toRadixString(16).padLeft(6, '0')}',
          ),
          onTap: () => _setColor(rgb),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 44,
            height: 44,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? scheme.primary : scheme.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(6),
              ),
              child: selected
                  ? Icon(
                      Icons.check,
                      size: 20,
                      color: color.computeLuminance() > .45
                          ? Colors.black
                          : Colors.white,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _channel(String label, String name, int shift) {
    final value = (_color >> shift) & 0xff;
    return Row(
      children: [
        Text(label),
        const SizedBox(width: 8),
        Expanded(
          child: Slider(
            key: ValueKey('danmaku-send-$label'),
            value: value.toDouble(),
            min: 0,
            max: 255,
            divisions: 255,
            semanticFormatterCallback: (value) => '$name ${value.round()}',
            onChanged: (value) => _setColor(
              (_color & ~(0xff << shift)) | (value.round() << shift),
            ),
          ),
        ),
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(14) * 2,
          child: Text('$value', textAlign: TextAlign.end),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final modeLabel = _modes.firstWhere((entry) => entry.$1 == _mode).$2;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Gửi phong cách đập phá', style: theme.textTheme.titleLarge),
              ),
              IconButton(
                tooltip: 'Đóng bảng kiểu',
                onPressed: widget.onCancel,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('Vị trí đập', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (mode, label) in _modes)
                ChoiceChip(
                  label: Text(label),
                  selected: _mode == mode,
                  onSelected: (_) => setState(() => _mode = mode),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Màu đập', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final (color, label) in _colors) _swatch(color, label),
              Tooltip(
                message: widget.canSendColorful ? 'Màu hội viên' : 'Màu thành viên (dành riêng cho thành viên lớn)',
                child: Semantics(
                  label: 'Màu hội viên',
                  selected: _colorful,
                  enabled: widget.canSendColorful,
                  button: true,
                  child: InkWell(
                    key: const ValueKey('danmaku-send-vip'),
                    onTap: !widget.canSendColorful
                        ? null
                        : () => setState(() {
                            _colorful = true;
                            _valid = true;
                            _custom = false;
                          }),
                    borderRadius: BorderRadius.circular(10),
                    child: Opacity(
                      opacity: widget.canSendColorful ? 1 : .4,
                      child: Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _colorful
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant,
                            width: _colorful ? 2 : 1,
                          ),
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: danmakuColorfulGradient,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Icon(
                            _colorful ? Icons.check : Icons.workspace_premium,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () {
              if (_colorful) _setColor(_color);
              if (_custom && !_valid) _setColor(_color);
              setState(() => _custom = !_custom);
            },
            icon: Icon(_custom ? Icons.expand_less : Icons.tune),
            label: const Text('Màu tùy chỉnh'),
          ),
          if (_custom) ...[
            TextField(
              key: const ValueKey('danmaku-send-hex'),
              controller: _hex,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')),
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: InputDecoration(
                labelText: 'Mã màu',
                prefixText: '#',
                hintText: 'RRGGBB',
                errorText: _valid ? null : 'Vui lòng nhập đầy đủ mã màu gồm 6 chữ số',
              ),
              onChanged: (value) => setState(() {
                final parsed = value.length == 6
                    ? int.tryParse(value, radix: 16)
                    : null;
                _valid = parsed != null;
                if (parsed != null) {
                  _color = parsed;
                  _colorful = false;
                }
              }),
              onSubmitted: (_) => _apply(),
            ),
            _channel('R', 'Màu đỏ', 16),
            _channel('G', 'Màu xanh lá cây', 8),
            _channel('B', 'Màu xanh', 0),
          ],
          const SizedBox(height: 8),
          Text(
            'Xem trước · $modeLabel · ${_colorful ? '会员彩色' : '#$_hexValue'}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                for (final background in [
                  const Color(0xff171b24),
                  const Color(0xfff0f2f5),
                ])
                  Expanded(
                    child: ColoredBox(
                      color: background,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        child: _colorful
                            ? Stack(
                                alignment: Alignment.center,
                                children: [
                                  ShaderMask(
                                    shaderCallback:
                                        danmakuColorfulGradient.createShader,
                                    child: Text(
                                      'Xem trước danmaku',
                                      style: TextStyle(
                                        fontSize: 18,
                                        foreground: Paint()
                                          ..color = Colors.white
                                          ..style = PaintingStyle.stroke
                                          ..strokeWidth = 2,
                                      ),
                                    ),
                                  ),
                                  const Text(
                                    'Xem trước danmaku',
                                    style: TextStyle(
                                      fontSize: 18,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              )
                            : Text(
                                'Xem trước danmaku',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Color(0xff000000 | _color),
                                ),
                              ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_colorful && !widget.canSendColorful)
            const Text('Chặn màu thành viên yêu cầu quyền thành viên lớn hợp lệ, vui lòng chọn màu bình thường'),
          OverflowBar(
            spacing: 8,
            overflowSpacing: 8,
            alignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: widget.onCancel, child: const Text('Hủy')),
              FilledButton(
                onPressed: _valid && (!_colorful || widget.canSendColorful)
                    ? _apply
                    : null,
                child: const Text('Hoàn tất'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
