import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../domain/recommendation_settings.dart';
import '../../../shared/ui/app_dialog.dart';
import '../../../shared/ui/app_notice.dart';

final class RecommendationSettingsSection extends StatefulWidget {
  const RecommendationSettingsSection({
    super.key,
    required this.settings,
    required this.defaultSettings,
    required this.save,
  });

  final RecommendationSettings settings;
  final RecommendationSettings defaultSettings;
  final Future<void> Function(
    RecommendationSettings Function(RecommendationSettings) change,
  )
  save;

  @override
  State<RecommendationSettingsSection> createState() =>
      _RecommendationSettingsSectionState();
}

final class _RecommendationSettingsSectionState
    extends State<RecommendationSettingsSection> {
  Future<void> _save(
    RecommendationSettings Function(RecommendationSettings) change,
  ) async {
    try {
      await widget.save(change);
    } catch (_) {
      if (mounted) showAppNotice(context, 'Lưu cài đặt thất bại, vui lòng thử lại');
    }
  }

  Widget _toggle(
    String title,
    String subtitle,
    bool value,
    RecommendationSettings Function(RecommendationSettings, bool) change, {
    bool enabled = true,
  }) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: Text(subtitle),
    value: value,
    onChanged: enabled
        ? (value) => _save((current) => change(current, value))
        : null,
  );

  Widget _threshold(
    String name,
    String title,
    int value,
    List<int> values,
    String suffix,
    int maximum,
    RecommendationSettings Function(RecommendationSettings, int) change,
  ) => Padding(
    key: ValueKey('recommendation-$name'),
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final threshold in {...values, value}.toList()..sort())
              ChoiceChip(
                label: Text(threshold == 0 ? 'Không giới hạn' : '$threshold$suffix'),
                selected: value == threshold,
                onSelected: (_) =>
                    _save((current) => change(current, threshold)),
              ),
            ActionChip(
              label: const Text('Tùy chỉnh'),
              onPressed: () async {
                final result = await showAppDialog<int>(
                  context: context,
                  builder: (_) => _NumberDialog(
                    title: title,
                    value: value,
                    suffix: suffix,
                    maximum: maximum,
                  ),
                );
                if (mounted && result != null) {
                  await _save((current) => change(current, result));
                }
              },
            ),
          ],
        ),
      ],
    ),
  );

  Future<void> _editKeywords(bool category) async {
    final words = category
        ? widget.settings.categoryKeywords
        : widget.settings.titleKeywords;
    final result = await showAppDialog<List<String>>(
      context: context,
      builder: (_) => _KeywordDialog(category: category, words: words),
    );
    if (!mounted || result == null) return;
    await _save(
      (current) => category
          ? current.copyWith(categoryKeywords: result)
          : current.copyWith(titleKeywords: result),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Nguồn được đề xuất'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final source in RecommendationSource.values)
              ChoiceChip(
                label: Text(switch (source) {
                  RecommendationSource.web => 'Khuyến nghị trên web',
                  RecommendationSource.app => 'Đề xuất ứng dụng',
                  RecommendationSource.desktop => 'Máy tính để bàn/PC',
                }),
                selected: s.source == source,
                onSelected: (_) =>
                    _save((current) => current.copyWith(source: source)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text('Các nguồn phát video nổi bật'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final source in FeaturedSource.values)
              ChoiceChip(
                label: Text(switch (source) {
                  FeaturedSource.automatic => 'Theo dõi nền tảng',
                  FeaturedSource.desktop => 'Giao diện được chọn trên máy tính để bàn',
                  FeaturedSource.mobile => 'Giao diện Truyện Mobile',
                }),
                selected: s.featuredSource == source,
                onSelected: (_) => _save(
                  (current) => current.copyWith(featuredSource: source),
                ),
              ),
          ],
        ),
        _toggle(
          'Trang chủ Thẻ Story vào chế độ lên xuống',
          'Trên Android và iOS, chạm vào thẻ Home Story sau khi đóng sẽ mở ra các chi tiết video thông thường.',
          s.openStoryCardsInFeed,
          (current, value) => current.copyWith(openStoryCardsInFeed: value),
        ),
        _toggle(
          'Báo cáo số lần hiển thị và số lần nhấp vào thẻ được đề xuất',
          'Gửi các thẻ thực sự đã nhìn thấy và nhấp vào trong đề xuất trên trang chủ tới Bilibili để nhận phản hồi đề xuất.',
          s.reportInteractions,
          (current, value) => current.copyWith(reportInteractions: value),
        ),
        _toggle(
          'Giữ trang chủ được đề xuất để làm mới',
          'Sau khi làm mới, nội dung mới sẽ xuất hiện trước và tối đa 200 nội dung cuối cùng được giữ lại.',
          s.keepPrevious,
          (current, value) => current.copyWith(keepPrevious: value),
        ),
        _toggle(
          'Hiển thị lời nhắc vị trí nhìn thấy lần cuối',
          'Hiển thị gợi ý giữa đề xuất mới này và nội dung được giữ lại.',
          s.showPreviousMarker,
          (current, value) => current.copyWith(showPreviousMarker: value),
          enabled: s.keepPrevious,
        ),
        const Divider(),
        _threshold(
          'like-ratio',
          'Tỉ lệ like thấp nhất',
          s.minimumLikeRatio,
          RecommendationSettings.likeRatios,
          '%',
          RecommendationSettings.maximumLikeRatio,
          (current, value) => current.copyWith(minimumLikeRatio: value),
        ),
        const Text(
          'Được sử dụng cho các đề xuất, video phổ biến, thứ hạng, phân vùng và các video liên quan có bật tính năng lọc; nếu số lượt thích hoặc lượt xem không được cung cấp thì việc lọc sẽ không dựa trên tỷ lệ lượt thích.',
          style: TextStyle(fontSize: 12),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Bộ lọc từ khóa tiêu đề'),
          subtitle: Text(
            s.titleKeywords.isEmpty ? 'Chưa được đặt' : s.titleKeywords.join('、'),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _editKeywords(false),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Lọc từ khóa phân vùng'),
          subtitle: Text(
            s.categoryKeywords.isEmpty
                ? 'Chưa được đặt; chỉ lọc các video cung cấp tên phân vùng'
                : s.categoryKeywords.join('、'),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _editKeywords(true),
        ),
        _threshold(
          'duration',
          'Thời lượng video tối thiểu',
          s.minimumDurationSeconds,
          RecommendationSettings.durations,
          ' Giây',
          RecommendationSettings.maximumDurationSeconds,
          (current, value) => current.copyWith(minimumDurationSeconds: value),
        ),
        const Text(
          'Chỉ được sử dụng để đề xuất và cho phép lọc các video liên quan; thời lượng không xác định sẽ không tham gia lọc.',
          style: TextStyle(fontSize: 12),
        ),
        _threshold(
          'play-count',
          'Lượt xem tối thiểu',
          s.minimumPlayCount,
          RecommendationSettings.playCounts,
          '',
          RecommendationSettings.maximumPlayCount,
          (current, value) => current.copyWith(minimumPlayCount: value),
        ),
        _toggle(
          'Đã theo dõi bộ lọc đề xuất miễn trừ UP',
          'Khi trang chủ đề xuất các máy chủ UP có đánh dấu rõ ràng là đã theo dõi thì video của họ sẽ được giữ lại; các danh sách khác vẫn sẽ được lọc theo quy định.',
          s.exemptFollowed,
          (current, value) => current.copyWith(exemptFollowed: value),
        ),
        _toggle(
          'Bộ lọc cũng được áp dụng cho các video liên quan đến trang chi tiết',
          'Chỉ danh sách video liên quan bị ảnh hưởng; tìm kiếm, cập nhật, lịch sử, mục yêu thích và nội dung tải xuống vẫn giữ nguyên nội dung gốc.',
          s.filterRelated,
          (current, value) => current.copyWith(filterRelated: value),
        ),
        const Text(
          'Sửa đổi các điều kiện lọc để lọc ngay các video đã tải mà không cần tìm nạp lại. Từ khóa được đối sánh như văn bản bình thường, bỏ qua chữ hoa chữ thường.',
          style: TextStyle(fontSize: 12),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _save((_) => widget.defaultSettings),
            child: const Text('Khôi phục cài đặt mặc định của luồng đề xuất'),
          ),
        ),
      ],
    );
  }
}

final class _NumberDialog extends StatefulWidget {
  const _NumberDialog({
    required this.title,
    required this.value,
    required this.suffix,
    required this.maximum,
  });
  final String title, suffix;
  final int value, maximum;
  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

final class _NumberDialogState extends State<_NumberDialog> {
  final _form = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: '${widget.value}');
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('${widget.title} tùy chỉnh'),
    content: SizedBox(
      width: 360,
      child: Form(
        key: _form,
        child: TextFormField(
          key: const ValueKey('recommendation-custom-threshold'),
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: widget.maximum.toString().length,
          decoration: InputDecoration(
            suffixText: widget.suffix,
            helperText: '0 có nghĩa là không có giới hạn, ${widget.maximum} tối đa',
          ),
          validator: (text) {
            final value = int.tryParse(text ?? '');
            return value == null || value < 0 || value > widget.maximum
                ? 'Vui lòng nhập số nguyên từ 0 đến ${widget.maximum}'
                : null;
          },
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: () {
          final value = int.tryParse(_controller.text);
          if (_form.currentState?.validate() == true && value != null) {
            Navigator.of(context).pop(value);
          }
        },
        child: const Text('Lưu'),
      ),
    ],
  );
}

final class _KeywordDialog extends StatefulWidget {
  const _KeywordDialog({required this.category, required this.words});
  final bool category;
  final List<String> words;
  @override
  State<_KeywordDialog> createState() => _KeywordDialogState();
}

final class _KeywordDialogState extends State<_KeywordDialog> {
  final _form = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.words.join('\n'));
  List<String> _words(String text) => text
      .split('\n')
      .map((word) => word.trim())
      .where((word) => word.isNotEmpty)
      .toSet()
      .toList();
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.category ? 'Lọc từ khóa phân vùng' : 'Bộ lọc từ khóa tiêu đề'),
    content: SizedBox(
      width: 440,
      child: Form(
        key: _form,
        child: TextFormField(
          key: const ValueKey('recommendation-keywords'),
          controller: _controller,
          autofocus: true,
          minLines: 4,
          maxLines: 8,
          maxLength:
              RecommendationSettings.maximumKeywords *
              (RecommendationSettings.maximumKeywordLength + 1),
          decoration: const InputDecoration(
            helperText: 'Một từ khóa văn bản thông thường trên mỗi dòng, tối đa 32\nMỗi dòng có tối đa 64 ký tự; đóng bộ lọc này sau khi xóa',
            helperMaxLines: 3,
          ),
          validator: (text) {
            final words = _words(text ?? '');
            if (words.length > RecommendationSettings.maximumKeywords) {
              return 'Thiết lập tối đa 32 từ khóa';
            }
            if (words.any(
              (word) =>
                  word.length > RecommendationSettings.maximumKeywordLength,
            )) {
              return 'Tối đa 64 ký tự cho mỗi từ khóa';
            }
            return null;
          },
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState?.validate() == true) {
            Navigator.of(context).pop(_words(_controller.text));
          }
        },
        child: const Text('Lưu'),
      ),
    ],
  );
}
