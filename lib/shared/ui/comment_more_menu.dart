import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/comments/application/comment_image_saver.dart';
import '../../features/comments/application/comments_controller.dart';
import '../../features/comments/domain/comments_repository.dart';
import 'app_dialog.dart';
import 'app_notice.dart';
import 'comment_rich_content.dart';
import 'save_widget_image.dart';

enum _Action { copy, save, report, pin, delete }

Future<void> showCommentMoreMenu({
  required BuildContext context,
  required BuildContext anchor,
  required WidgetRef ref,
  required NotifierProvider<CommentsController, CommentsState> provider,
  required String id,
  required bool Function() isCurrent,
}) async {
  final state = ref.read(provider);
  final target = state.findComment(id);
  if (target == null) return;
  final comment = target.entry;
  final controller = ref.read(provider.notifier);
  final box = anchor.findRenderObject() as RenderBox;
  final overlay =
      Navigator.of(anchor).overlay!.context.findRenderObject() as RenderBox;
  final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
  bool current() =>
      context.mounted &&
      isCurrent() &&
      controller.isCurrentAccount(state.accountScope, state.sessionEpoch);
  final writable = !state.busy && !state.loading && !state.replyLoading;
  final pinLabel = comment.isUpPinned ? 'Bỏ ghim' : 'Ghim lên đầu';
  PopupMenuItem<_Action> item(
    _Action value,
    IconData icon,
    String label, {
    bool enabled = true,
  }) => PopupMenuItem(
    value: value,
    enabled: enabled,
    child: Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: value == _Action.delete && enabled
              ? Theme.of(context).colorScheme.error
              : null,
        ),
        const SizedBox(width: 12),
        Flexible(child: Text(label)),
      ],
    ),
  );
  final selected = await showMenu<_Action>(
    context: anchor,
    position: RelativeRect.fromRect(
      origin & box.size,
      Offset.zero & overlay.size,
    ),
    items: [
      item(
        _Action.copy,
        Icons.copy_all_outlined,
        'Sao chép tất cả',
        enabled: comment.message.isNotEmpty,
      ),
      item(
        _Action.save,
        Icons.save_alt,
        'Lưu bình luận',
        enabled: ref.read(commentImageSaverProvider) != null,
      ),
      if (state.signedIn)
        item(
          _Action.report,
          Icons.flag_outlined,
          'Báo cáo',
          enabled: writable && !state.uncertain.contains('report:$id'),
        ),
      if (state.isUpper && target.rootId == null)
        item(
          _Action.pin,
          Icons.vertical_align_top,
          pinLabel,
          enabled: writable,
        ),
      if (state.canDelete(comment))
        item(_Action.delete, Icons.delete_outline, 'Xóa', enabled: writable),
    ],
  );
  if (!context.mounted || selected == null || !current()) return;
  Future<bool> confirm(String title, String body) async =>
      await showAppDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(title),
          scrollable: true,
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('OK'),
            ),
          ],
        ),
      ) ==
      true;
  var success = true;
  String notice;
  switch (selected) {
    case _Action.copy:
      try {
        await Clipboard.setData(ClipboardData(text: comment.message));
        notice = 'Đã sao chép nhận xét';
      } on PlatformException {
        notice = 'Sao chép thất bại, vui lòng thử lại';
      }
    case _Action.save:
      await showAppDialog<void>(
        context: context,
        builder: (_) => _SaveCommentDialog(comment: comment),
      );
      return;
    case _Action.report:
      final report = await showAppDialog<({int reason, String description})>(
        context: context,
        builder: (_) => const _ReportDialog(),
      );
      if (report == null || !current()) return;
      success = await controller.reportComment(
        id,
        report.reason,
        report.description,
      );
      notice = 'Đã gửi báo cáo';
    case _Action.pin:
      if (!comment.isUpPinned &&
          !await confirm('Bình luận được ghim', 'Ghim bình luận này? Các chân chính UP hiện tại sẽ được thay thế.')) {
        return;
      }
      if (!current()) return;
      success = await controller.setPinned(id, !comment.isUpPinned);
      notice = 'Đã $pinLabel';
    case _Action.delete:
      if (!await confirm(
        'Xóa bình luận',
        'Bạn có chắc chắn muốn xóa nhận xét này của @${comment.author} không? \n\n${comment.message}',
      )) {
        return;
      }
      if (!current()) return;
      success = await controller.deleteComment(id);
      notice = 'Đã xóa bình luận';
  }
  if (!context.mounted || !current()) return;
  if (success) {
    showAppNotice(context, notice);
  } else if (ref.read(provider).message case final message?) {
    showAppNotice(context, message);
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();
  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  static const reasons = {
    1: 'Quảng cáo thư rác',
    3: 'Làm mới màn hình',
    4: 'Bắt đầu một cuộc chiến',
    7: 'Công kích cá nhân',
    15: 'Xâm phạm quyền riêng tư',
    9: 'Vi phạm pháp luật và các quy định',
    2: 'Khiêu dâm',
    10: 'Thô tục',
    12: 'Cá cược, lừa đảo',
    23: 'Thông tin bất hợp pháp liên kết bên ngoài',
    19: 'Tin đồn chính trị',
    20: 'Tin đồn về các sự kiện xã hội',
    22: 'Thông tin sai lệch',
    5: 'Tiết lộ nội dung',
    8: 'Video không liên quan',
    18: 'Xổ số trái phép',
    17: 'Thông tin bất lợi cho thanh thiếu niên',
    0: 'Khác',
  };
  int? _reason;
  String _description = '';
  @override
  Widget build(BuildContext context) {
    final reason = _reason;
    final required = reason == 0 || reason == 22;
    return AlertDialog(
      title: const Text('Báo cáo nhận xét'),
      scrollable: true,
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Lý do báo cáo'),
              items: [
                for (final entry in reasons.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (v) => setState(() => _reason = v),
            ),
            const SizedBox(height: 12),
            TextField(
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: required ? 'Hướng dẫn bổ sung (bắt buộc)' : 'Hướng dẫn bổ sung (tùy chọn)',
              ),
              onChanged: (text) => setState(() => _description = text.trim()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: reason == null || required && _description.isEmpty
              ? null
              : () => Navigator.pop(context, (
                  reason: reason,
                  description: _description,
                )),
          child: const Text('Gửi báo cáo'),
        ),
      ],
    );
  }
}

class _SaveCommentDialog extends ConsumerStatefulWidget {
  const _SaveCommentDialog({required this.comment});
  final CommentEntry comment;
  @override
  ConsumerState<_SaveCommentDialog> createState() => _SaveCommentDialogState();
}

class _SaveCommentDialogState extends ConsumerState<_SaveCommentDialog> {
  final _preview = GlobalKey();
  bool _saving = false;

  Future<void> _save() async {
    final saver = ref.read(commentImageSaverProvider);
    if (_saving || saver == null) return;
    setState(() => _saving = true);
    try {
      final png = await captureWidgetPng(_preview, pixelRatio: 2);
      if (!mounted) return;
      final path = await saver(png);
      if (mounted && path != null) {
        showAppNotice(context, 'Hình ảnh bình luận đã được lưu vào $path');
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) showAppNotice(context, 'Không thể lưu hình ảnh bình luận, vui lòng thử lại sau');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: const Text('Lưu bình luận'),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: RepaintBoundary(
          key: _preview,
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CommentAuthorHeader(comment: widget.comment),
                  const SizedBox(height: 8),
                  CommentRichContent(comment: widget.comment),
                ],
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Đang lưu…' : 'Lưu ảnh'),
        ),
      ],
    ),
  );
}
