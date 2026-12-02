import 'package:material_ui/material_ui.dart';

import '../../domain/playback_rates.dart';
import 'app_dialog.dart';

class PlaybackRateOptionsSetting extends StatefulWidget {
  const PlaybackRateOptionsSetting({
    super.key,
    required this.rates,
    required this.onChanged,
  });

  final List<double> rates;
  final Future<void> Function(List<double>) onChanged;

  @override
  State<PlaybackRateOptionsSetting> createState() =>
      _PlaybackRateOptionsSettingState();
}

class _PlaybackRateOptionsSettingState
    extends State<PlaybackRateOptionsSetting> {
  bool _saving = false;
  String? _error;

  Future<void> _save(List<double> rates) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onChanged(rates);
    } catch (_) {
      if (mounted) setState(() => _error = 'Lưu cài đặt thất bại, vui lòng thử lại');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _add() async {
    final rate = await showAppDialog<double>(
      context: context,
      builder: (_) => _AddPlaybackRateDialog(rates: widget.rates),
    );
    if (!mounted || rate == null || _saving) return;
    if (widget.rates.contains(rate) ||
        widget.rates.length >= PlaybackRates.maxOptions) {
      return;
    }
    await _save([...widget.rates, rate]);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Tùy chọn tốc độ gấp đôi (${widget.rates.length}/${PlaybackRates.maxOptions})'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final rate in widget.rates)
              InputChip(
                label: Text('${rate}x'),
                avatar: PlaybackRates.requiredValues.contains(rate)
                    ? const Icon(Icons.lock_outline, size: 16)
                    : null,
                deleteButtonTooltipMessage: 'Xóa ${rate}x',
                onDeleted:
                    _saving || PlaybackRates.requiredValues.contains(rate)
                    ? null
                    : () => _save([
                        for (final value in widget.rates)
                          if (value != rate) value,
                      ]),
              ),
            OutlinedButton.icon(
              onPressed:
                  _saving || widget.rates.length >= PlaybackRates.maxOptions
                  ? null
                  : _add,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Thêm tốc độ gấp đôi'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Tối đa 9 mục, đặt trước cố định 0,5x, 1,0x, 2,0x. Trở về 1,0 lần sau khi loại bỏ hệ số nhân mặc định.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (_error case final error?)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
  );
}

class _AddPlaybackRateDialog extends StatefulWidget {
  const _AddPlaybackRateDialog({required this.rates});
  final List<double> rates;

  @override
  State<_AddPlaybackRateDialog> createState() => _AddPlaybackRateDialogState();
}

class _AddPlaybackRateDialogState extends State<_AddPlaybackRateDialog> {
  final _form = GlobalKey<FormState>();
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  String? _validate(String? text) {
    final value = text?.trim() ?? '';
    final rate = double.tryParse(value);
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(value) ||
        rate == null ||
        !PlaybackRates.isValid(rate)) {
      return 'Vui lòng nhập 0,25~5,0, tối đa hai chữ số thập phân';
    }
    if (widget.rates.contains(rate)) return 'Tốc độ đã tồn tại';
    return null;
  }

  void _submit() {
    if (_form.currentState?.validate() == true) {
      Navigator.of(context).pop(double.parse(_input.text.trim()));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Thêm tốc độ gấp đôi'),
    content: SingleChildScrollView(
      child: Form(
        key: _form,
        child: TextFormField(
          controller: _input,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Phát tốc độ gấp đôi',
            hintText: 'Ví dụ 1,75',
            suffixText: 'x',
            helperText: '0,25～5,0, tối đa hai chữ số thập phân',
            errorMaxLines: 2,
          ),
          validator: _validate,
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Hủy'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Thêm')),
    ],
  );
}
