import 'package:material_ui/material_ui.dart';

import 'system_font_picker.dart';

import '../../features/settings/domain/app_settings.dart';

/// Shared editor for global settings and the in-player dialog.
final class DanmakuSettingsControls extends StatefulWidget {
  const DanmakuSettingsControls({
    super.key,
    required this.settings,
    required this.save,
  });
  final AppSettings settings;
  final Future<void> Function(AppSettings Function(AppSettings)) save;
  @override
  State<DanmakuSettingsControls> createState() =>
      _DanmakuSettingsControlsState();
}

final class _DanmakuSettingsControlsState
    extends State<DanmakuSettingsControls> {
  final _word = TextEditingController();
  late final _offset = TextEditingController(
    text: _seconds(widget.settings.danmakuOffset),
  );
  final _offsetFocus = FocusNode();
  String? _error;

  static String _seconds(Duration value) =>
      (value.inMilliseconds / 1000).toString();
  @override
  void didUpdateWidget(covariant DanmakuSettingsControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_offsetFocus.hasFocus) {
      _offset.text = _seconds(widget.settings.danmakuOffset);
    }
  }

  @override
  void dispose() {
    _word.dispose();
    _offset.dispose();
    _offsetFocus.dispose();
    super.dispose();
  }

  Future<void> _save(AppSettings Function(AppSettings) change) async {
    try {
      await widget.save(change);
      if (mounted) setState(() => _error = null);
    } catch (_) {
      if (mounted) setState(() => _error = 'Lưu cài đặt thất bại, vui lòng thử lại');
    }
  }

  Widget _toggle(
    String title,
    bool value,
    AppSettings Function(AppSettings, bool) change,
  ) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    value: value,
    onChanged: (v) => _save((s) => change(s, v)),
  );

  Widget _slider(
    String title,
    String key,
    double value,
    double min,
    double max,
    AppSettings Function(AppSettings, double) change, {
    int? divisions,
    String suffix = '',
  }) => _DanmakuSlider(
    key: ValueKey(key),
    title: title,
    value: value,
    min: min,
    max: max,
    divisions: divisions,
    suffix: suffix,
    save: (v) => _save((s) => change(s, v)),
  );

  Widget _choice<T>(
    String title,
    String key,
    T value,
    Map<T, String> choices,
    AppSettings Function(AppSettings, T) change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title),
      DropdownButton<T>(
        key: ValueKey(key),
        isExpanded: true,
        value: value,
        items: [
          for (final e in choices.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: (v) {
          if (v != null) _save((s) => change(s, v));
        },
      ),
    ],
  );

  Future<void> _setOffset() async {
    final seconds = double.tryParse(_offset.text.trim());
    if (seconds == null || !seconds.isFinite || seconds < -60 || seconds > 60) {
      setState(() => _error = 'Vui lòng nhập -60 đến 60 giây để bù đắp cho rào cản.');
      return;
    }
    _offsetFocus.unfocus();
    await _save(
      (s) => s.copyWith(
        danmakuOffset: Duration(milliseconds: (seconds * 1000).round()),
      ),
    );
    if (mounted) _offset.text = _seconds(widget.settings.danmakuOffset);
  }

  Future<void> _adjustOffset(Duration delta, {bool reset = false}) async {
    _offsetFocus.unfocus();
    await _save(
      (s) => s.copyWith(
        danmakuOffset: reset ? Duration.zero : s.danmakuOffset + delta,
      ),
    );
    if (mounted) _offset.text = _seconds(widget.settings.danmakuOffset);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _toggle(
          'Hiển thị rào chắn',
          s.danmakuEnabled,
          (s, v) => s.copyWith(danmakuEnabled: v),
        ),
        _toggle(
          'Ẩn rào cản cuộn',
          !s.danmakuScrollEnabled,
          (s, v) => s.copyWith(danmakuScrollEnabled: !v),
        ),
        _slider(
          'Khu vực trưng bày',
          'danmaku-area',
          s.danmakuArea,
          .25,
          1,
          (s, v) => s.copyWith(danmakuArea: v),
        ),
        const Text('Diện tích lớn nhất được sử dụng từ trên xuống sẽ không được lấp đầy khi có ít rào chắn.'),
        _slider(
          'Chia tỷ lệ kích thước phông chữ',
          'danmaku-font-scale',
          s.danmakuFontScale,
          .2,
          1.5,
          (s, v) => s.copyWith(danmakuFontScale: v),
          suffix: '×',
        ),
        _slider(
          'Tốc độ cuộn',
          'danmaku-speed',
          s.danmakuSpeed,
          .5,
          2,
          (s, v) => s.copyWith(danmakuSpeed: v),
          suffix: '×',
        ),
        _slider(
          'Khoảng cách dòng rào cản',
          'danmaku-line-spacing',
          s.danmakuLineSpacing,
          0,
          100,
          (s, v) => s.copyWith(danmakuLineSpacing: v),
          divisions: 100,
          suffix: ' px',
        ),
        const Text('Khoảng cách từ cuối dòng văn bản trước đến đầu dòng văn bản tiếp theo. Khi 0, hai dòng nằm ngay cạnh nhau.'),
        _slider(
          'Độ mờ đục',
          'danmaku-opacity',
          s.danmakuOpacity,
          .2,
          1,
          (s, v) => s.copyWith(danmakuOpacity: v),
        ),
        _slider(
          'Khoảng cách hàng đầu',
          'danmaku-top-margin',
          s.danmakuTopMargin,
          0,
          200,
          (s, v) => s.copyWith(danmakuTopMargin: v),
          divisions: 50,
          suffix: ' px',
        ),
        _slider(
          'Số màn hình giống nhau (0 có nghĩa là tự động)',
          'danmaku-on-screen',
          s.danmakuMaxOnScreen.toDouble(),
          0,
          120,
          (s, v) => s.copyWith(danmakuMaxOnScreen: v.round()),
          divisions: 120,
          suffix: ' Bài viết',
        ),
        const Text('Tối đa 120 mục trên cùng một màn hình; con số thực tế còn bị giới hạn bởi số lượng trên giây, vùng hiển thị và track chống chồng chéo.'),
        _slider(
          'Số lượng tối đa mỗi giây (0 nghĩa là không có giới hạn)',
          'danmaku-density',
          s.danmakuMaxPerSecond.toDouble(),
          0,
          100,
          (s, v) => s.copyWith(danmakuMaxPerSecond: v.round()),
          divisions: 100,
          suffix: ' Bài viết',
        ),
        _choice('Phông chữ Danmaku', 'danmaku-font', s.danmakuFont, {
          DanmakuFontPreference.system: 'Mặc định hệ thống',
          DanmakuFontPreference.harmonyOsSans: 'HarmonyOS Sans',
          DanmakuFontPreference.douyinSans: 'Font Douyin',
          if (s.danmakuFont == DanmakuFontPreference.installed)
            DanmakuFontPreference.installed:
                'Phông chữ hệ thống: ${s.danmakuSystemFontFamily}',
        }, (s, v) => s.copyWith(danmakuFont: v)),
        SystemFontPicker(
          family: s.danmakuFont == DanmakuFontPreference.installed
              ? s.danmakuSystemFontFamily
              : null,
          onSelected: (family) => _save(
            (s) => s.copyWith(
              danmakuFont: DanmakuFontPreference.installed,
              danmakuSystemFontFamily: family,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('Độ bù của rào cản (giây)'),
        const Text('Số dương trễ, số âm tăng; phát sóng trực tiếp chỉ hỗ trợ độ trễ.', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey('danmaku-offset'),
          controller: _offset,
          focusNode: _offsetFocus,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onSubmitted: (_) => _setOffset(),
          decoration: InputDecoration(
            isDense: true,
            suffixText: 'Giây',
            suffixIcon: IconButton(
              tooltip: 'Áp dụng bù đắp rào cản',
              onPressed: _setOffset,
              icon: const Icon(Icons.check),
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed: () => _adjustOffset(const Duration(seconds: -1)),
              child: const Text('-1 giây'),
            ),
            TextButton(
              onPressed: () => _adjustOffset(const Duration(seconds: 1)),
              child: const Text('+1 giây'),
            ),
            TextButton(
              onPressed: () => _adjustOffset(Duration.zero, reset: true),
              child: const Text('Thiết lập lại bù đắp'),
            ),
          ],
        ),
        _toggle('Phông chữ đậm', s.danmakuBold, (s, v) => s.copyWith(danmakuBold: v)),
        _choice('Phong cách đập phá', 'danmaku-style', s.danmakuStyle, const {
          DanmakuStylePreference.shadow: 'Cái bóng',
          DanmakuStylePreference.stroke: 'Đột quỵ',
          DanmakuStylePreference.plain: 'Không có hiệu lực',
        }, (s, v) => s.copyWith(danmakuStyle: v)),
        _toggle(
          'Hợp nhất các bình luận trùng lặp',
          s.danmakuMergeDuplicates,
          (s, v) => s.copyWith(danmakuMergeDuplicates: v),
        ),
        _slider(
          'Mức độ chặn (0 có nghĩa là không chặn, chỉ theo yêu cầu)',
          'danmaku-weight',
          s.danmakuMinimumWeight.toDouble(),
          0,
          10,
          (s, v) => s.copyWith(danmakuMinimumWeight: v.round()),
          divisions: 10,
          suffix: ' Cấp độ',
        ),
        _toggle(
          'Hiển thị rào cản màu thành viên',
          s.danmakuShowVip,
          (s, v) => s.copyWith(danmakuShowVip: v),
        ),
        _toggle(
          'Chặn rào chắn màu',
          s.danmakuBlockColored,
          (s, v) => s.copyWith(danmakuBlockColored: v),
        ),
        _toggle(
          'Danmaku hàng đầu',
          s.danmakuTopEnabled,
          (s, v) => s.copyWith(danmakuTopEnabled: v),
        ),
        _toggle(
          'Danmaku đáy',
          s.danmakuBottomEnabled,
          (s, v) => s.copyWith(danmakuBottomEnabled: v),
        ),
        const Text('Chặn từ khóa (tối đa 200 mục, mỗi mục 100 từ)'),
        TextField(
          key: const ValueKey('danmaku-blocked-word'),
          controller: _word,
          maxLength: 100,
          decoration: const InputDecoration(hintText: 'Nhập từ khóa cần chặn'),
        ),
        TextButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Thêm từ khóa'),
          onPressed: () async {
            final word = _word.text.trim();
            if (word.isEmpty) return;
            await _save(
              (s) => s.copyWith(
                danmakuBlockedWords: [...s.danmakuBlockedWords, word],
              ),
            );
            if (mounted && _error == null) _word.clear();
          },
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final word in s.danmakuBlockedWords)
              InputChip(
                label: Text(word),
                onDeleted: () => _save(
                  (s) => s.copyWith(
                    danmakuBlockedWords: s.danmakuBlockedWords
                        .where((v) => v != word)
                        .toList(),
                  ),
                ),
              ),
          ],
        ),
        if (_error != null)
          Text(
            _error ?? '',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}

final class _DanmakuSlider extends StatefulWidget {
  const _DanmakuSlider({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.save,
    required this.suffix,
    this.divisions,
  });
  final String title, suffix;
  final double value, min, max;
  final int? divisions;
  final Future<void> Function(double) save;
  @override
  State<_DanmakuSlider> createState() => _DanmakuSliderState();
}

final class _DanmakuSliderState extends State<_DanmakuSlider> {
  double? _draft;
  @override
  Widget build(BuildContext context) {
    final value = (_draft ?? widget.value).clamp(widget.min, widget.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            '${widget.title}  ${value.toStringAsFixed(widget.max > 3 ? 0 : 2)}${widget.suffix}',
          ),
        ),
        Slider(
          value: value,
          min: widget.min,
          max: widget.max,
          divisions:
              widget.divisions ?? ((widget.max - widget.min) * 20).round(),
          onChanged: (v) => setState(() => _draft = v),
          onChangeEnd: (v) async {
            await widget.save(v);
            if (mounted) setState(() => _draft = null);
          },
        ),
      ],
    );
  }
}
