import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/dynamic_post.dart';
import '../../domain/user.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/dynamic/application/dynamic_actions_controller.dart';
import '../../features/dynamic/application/dynamic_composer_controller.dart';
import '../../features/dynamic/application/dynamic_content_state.dart';
import '../../features/dynamic/application/dynamic_management_controller.dart';
import '../../features/dynamic/domain/dynamic_draft.dart' show DynamicMention;
import '../../features/image_viewer/application/image_viewer_controller.dart';
import '../../features/profile/application/profile_actions_controller.dart';
import '../../features/video/domain/video_card_interactions.dart';
import 'app_dialog.dart';
import 'app_notice.dart';
import 'save_widget_image.dart';
import 'dynamic_compose_editor.dart';
import 'dynamic_post_card.dart';
import 'dynamic_publish_forms.dart';
import 'video_card_interaction_scope.dart';
import 'video_card_menu_sheet.dart';

Future<void> showDynamicPostMenu(
  BuildContext context,
  DynamicPost post, {
  VoidCallback? onShare,
  ValueChanged<Uri>? onOpenLink,
  VoidCallback? onLogin,
}) => showAppDialog<void>(
  context: context,
  builder: (_) => DynamicPostMenu(
    post: post,
    onShare: onShare,
    onOpenLink: onOpenLink,
    onLogin: onLogin,
  ),
);

class DynamicPostMenu extends ConsumerWidget {
  const DynamicPostMenu({
    super.key,
    required this.post,
    this.onShare,
    this.onOpenLink,
    this.onLogin,
  });
  final DynamicPost post;
  final VoidCallback? onShare, onLogin;
  final ValueChanged<Uri>? onOpenLink;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overlay = ref.watch(dynamicContentProvider),
        current = overlay.posts[post.id] ?? post;
    final provider = dynamicManagementProvider(post.id),
        state = ref.watch(provider),
        controller = ref.read(provider.notifier);
    final auth = ref.watch(authControllerProvider),
        repo = ref.watch(dynamicRepositoryProvider);
    final menuScope = repo?.accountScope, menuEpoch = repo?.sessionEpoch;
    bool sameAccount() =>
        context.mounted &&
        repo?.accountScope == menuScope &&
        repo?.sessionEpoch == menuEpoch;
    final own = controller.owns(current),
        locks = overlay.locked[post.id] ?? const <String>{};
    void notice() {
      final m = ref.read(provider).message;
      if (context.mounted && m != null) showAppNotice(context, m);
    }

    Future<bool> confirm(String title, String text) async =>
        await showAppDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(child: Text(text)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('OK'),
              ),
            ],
          ),
        ) ==
        true;
    Future<void> run(
      Future<bool> Function() work,
      String success, {
      bool needsLogin = true,
    }) async {
      if (!sameAccount()) return;
      if (needsLogin && !auth.isSignedIn) {
        onLogin?.call();
        if (onLogin == null) showAppNotice(context, 'Vui lòng đăng nhập để thực hiện');
        return;
      }
      if (await work()) {
        if (context.mounted) showAppNotice(context, success);
      } else {
        notice();
      }
    }

    Widget item(
      String text,
      IconData icon,
      VoidCallback? tap, {
      String? action,
    }) => ListTile(
      leading: Icon(icon),
      title: Text(text),
      enabled: !state.busy && (action == null || !locks.contains(action)),
      onTap: tap,
    );
    Future<void> copy(String value) async {
      try {
        await Clipboard.setData(ClipboardData(text: value));
        if (context.mounted) showAppNotice(context, 'Đã sao chép');
      } on PlatformException {
        if (context.mounted) showAppNotice(context, 'Sao chép thất bại, vui lòng thử lại');
      }
    }

    final video = current.video ?? current.original?.video;
    final toggle = VideoCardInteractionScope.maybeOf(context)?.interactions;
    return PopScope(
      canPop: !state.busy,
      child: DynamicFormDialog(
        title: 'Hoạt động động',
        canClose: !state.busy,
        body: ListView(
          children: [
            Text(
              current.authorName,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            item('Chia sẻ bài đăng', Icons.share_outlined, () {
              Navigator.pop(context);
              onShare?.call();
            }),
            item(
              'Sao chép liên kết động',
              Icons.link,
              () => copy(
                Uri.https('t.bilibili.com', '/${current.id}').toString(),
              ),
            ),
            item(
              'Sao chép văn bản động',
              Icons.copy,
              () => copy(
                [
                  current.title,
                  current.text,
                ].where((s) => s.isNotEmpty).join('\n'),
              ),
            ),
            item('Lưu cập nhật', Icons.save_alt, () async {
              await showAppDialog<void>(
                context: context,
                builder: (_) => DynamicPostSaveDialog(post: current),
              );
            }),
            if (video != null && toggle is VideoCardWatchLaterToggle)
              item('Xem sau', Icons.watch_later_outlined, () async {
                final result = await (toggle as VideoCardWatchLaterToggle)
                    .addWatchLater(video.id);
                if (context.mounted) {
                  final message = watchLaterResultMessage(result);
                  if (message != null) showAppNotice(context, message);
                }
              }),
            if (!current.unavailable &&
                current.authorId != null &&
                const {11, 12, 17}.contains(current.commentTarget?.type.value))
              item(
                'Chia sẻ tới tin nhắn',
                Icons.forward_to_inbox,
                () =>
                    sharePostToMessage(context, ref, current, onLogin: onLogin),
              ),
            if (current.authorId != null && !own)
              item('Tạm thời chặn chủ sở hữu UP', Icons.visibility_off_outlined, () {
                ref
                    .read(dynamicContentProvider.notifier)
                    .hideAuthor(current.authorId!.value, current.authorName);
                Navigator.pop(context);
              }),
            if (overlay.hiddenAuthors.isNotEmpty)
              item(
                'Quản lý chặn tạm thời',
                Icons.manage_accounts_outlined,
                () => showTemporaryDynamicBlocks(context),
              ),
            if (own) ...[
              const Divider(),
              item(
                current.pinned ? 'Bỏ ghim' : 'Tin tức hàng đầu',
                Icons.vertical_align_top,
                () => run(() => controller.pin(current), 'Cài đặt cố định đã được cập nhật'),
                action: 'pin',
              ),
              item('Phạm vi hiển thị', Icons.visibility_outlined, () async {
                final value = await showAppDialog<bool>(
                  context: context,
                  builder: (context) => SimpleDialog(
                    title: const Text('Phạm vi hiển thị'),
                    children: [
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Mọi người đều thấy'),
                      ),
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Chỉ mình tôi thấy'),
                      ),
                    ],
                  ),
                );
                if (value != null && sameAccount()) {
                  await run(
                    () => controller.visibility(current, value),
                    'Đã cập nhật phạm vi hiển thị',
                  );
                }
              }, action: 'visibility'),
              if (current.commentTarget != null)
                item('Cài đặt tương tác', Icons.mark_unread_chat_alt_outlined, () async {
                  if (!await controller.loadInteraction(current)) {
                    notice();
                    return;
                  }
                  if (context.mounted) {
                    await showAppDialog<void>(
                      context: context,
                      builder: (_) => _DynamicInteractionDialog(post: current),
                    );
                  }
                }),
              if (current.editable)
                item('Chỉnh sửa cập nhật', Icons.edit_note, () async {
                  final draft = await controller.editDraft(current);
                  if (draft == null) {
                    notice();
                    return;
                  }
                  if (!context.mounted) return;
                  final success = await showAppDialog<bool>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => ProviderScope(
                      overrides: [
                        dynamicComposerProvider.overrideWith(
                          () => DynamicComposerController(editDraft: draft),
                        ),
                      ],
                      child: Consumer(
                        builder: (context, ref, _) {
                          ref.listen(
                            dynamicComposerProvider.select((s) => s.uncertain),
                            (_, uncertain) {
                              if (uncertain) {
                                ref
                                    .read(dynamicContentProvider.notifier)
                                    .lock(current.id, 'edit');
                              }
                            },
                          );
                          return const DynamicComposeDialog();
                        },
                      ),
                    ),
                  );
                  if (success == true && context.mounted) {
                    await controller.refresh();
                    if (context.mounted) showAppNotice(context, 'Đã lưu sửa đổi động');
                  }
                }, action: 'edit'),
              item('Kiểm tra khả năng hiển thị công khai động', Icons.fact_check_outlined, () async {
                final ok = await controller.checkPublic(current);
                if (!context.mounted) return;
                if (!ok) {
                  notice();
                  return;
                }
                final visible = ref.read(provider).publicVisible;
                await showAppDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Khả năng hiển thị công khai bảng tin'),
                    content: SingleChildScrollView(
                      child: Text(
                        visible == true
                            ? 'Du khách có thể đọc bài viết này.'
                            : 'Khách truy cập tạm thời không thể đọc bản cập nhật này; kết quả này cũng có thể xảy ra nếu nó chỉ hiển thị với bạn hoặc phải được xem xét nội dung.',
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Đóng'),
                      ),
                    ],
                  ),
                );
              }),
              item('Xóa bản cập nhật', Icons.delete_outline, () async {
                if (await confirm('Xóa bản cập nhật', 'Bạn có chắc chắn muốn xóa bài đăng này? Nó không thể được phục hồi sau khi xóa.') &&
                    sameAccount()) {
                  if (await controller.remove(current)) {
                    if (context.mounted) Navigator.pop(context);
                  } else {
                    notice();
                  }
                }
              }, action: 'remove'),
            ] else if (current.authorId != null) ...[
              const Divider(),
              item('Báo cáo cập nhật', Icons.flag_outlined, () async {
                if (!auth.isSignedIn) {
                  onLogin?.call();
                  if (onLogin == null) showAppNotice(context, 'Vui lòng đăng nhập trước rồi báo cáo');
                  return;
                }
                await showAppDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => _DynamicReportDialog(post: current),
                );
              }, action: 'report'),
              item('Chặn chủ sở hữu UP', Icons.block, () async {
                if (!auth.isSignedIn) {
                  onLogin?.call();
                  if (onLogin == null) showAppNotice(context, 'Vui lòng đăng nhập trước rồi chặn');
                  return;
                }
                final blocked = await showAppDialog<bool>(
                  context: context,
                  builder: (_) => _DynamicBlockDialog(
                    author: current.authorId!,
                    name: current.authorName,
                    scope: menuScope,
                    epoch: menuEpoch,
                  ),
                );
                if (blocked == true && context.mounted && sameAccount()) {
                  ref
                      .read(dynamicContentProvider.notifier)
                      .hideAuthor(current.authorId!.value, current.authorName);
                  Navigator.pop(context);
                }
              }),
            ],
            item(
              'Làm mới trạng thái động',
              Icons.refresh,
              () => run(controller.refresh, 'Trạng thái động đã được làm mới', needsLogin: false),
            ),
            if (locks.isNotEmpty)
              const Text('Một số kết quả hoạt động cần được xác minh và việc gửi đi lặp lại đã bị chặn. Vui lòng làm mới nguồn cấp dữ liệu trước và kiểm tra nội dung đã xuất bản.'),
            if (state.message case final message?)
              Padding(padding: const EdgeInsets.all(12), child: Text(message)),
          ],
        ),
      ),
    );
  }
}

Future<void> showTemporaryDynamicBlocks(BuildContext context) =>
    showAppDialog<void>(
      context: context,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final authors = ref.watch(dynamicContentProvider).hiddenAuthors;
          return DynamicFormDialog(
            title: 'Đã tạm thời chặn UP master',
            body: ListView(
              children: [
                const Text('Khôi phục sau khi khởi động lại hoặc chuyển đổi tài khoản.'),
                if (authors.isEmpty) const Text('UP master không bị chặn tạm thời'),
                for (final e in authors.entries)
                  ListTile(
                    title: Text(e.value),
                    subtitle: Text('UID ${e.key}'),
                    trailing: TextButton(
                      onPressed: () => ref
                          .read(dynamicContentProvider.notifier)
                          .restoreAuthor(e.key),
                      child: const Text('Khôi phục hiển thị'),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );

class _DynamicInteractionDialog extends ConsumerWidget {
  const _DynamicInteractionDialog({required this.post});
  final DynamicPost post;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = dynamicManagementProvider(post.id),
        state = ref.watch(provider),
        s = state.interaction;
    final locked =
        ref
            .watch(dynamicContentProvider)
            .locked[post.id]
            ?.contains('interaction') ==
        true;
    return DynamicFormDialog(
      title: 'Cài đặt tương tác',
      canClose: !state.busy,
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Bình luận nổi bật'),
            value: s?.selected ?? false,
            onChanged: state.busy || locked || s?.canSelect != true
                ? null
                : (v) => ref
                      .read(provider.notifier)
                      .setInteraction(post, v ? 1 : 2),
          ),
          SwitchListTile(
            title: const Text('Cho phép bình luận'),
            value: s?.comments ?? false,
            onChanged: state.busy || locked || s?.canComment != true
                ? null
                : (v) => ref
                      .read(provider.notifier)
                      .setInteraction(post, v ? 4 : 3),
          ),
          if (state.message case final message?) Text(message),
        ],
      ),
      actions: [
        TextButton(
          onPressed: state.busy
              ? null
              : () => ref.read(provider.notifier).loadInteraction(post),
          child: const Text('Làm mới cài đặt'),
        ),
      ],
    );
  }
}

class _DynamicBlockDialog extends ConsumerWidget {
  const _DynamicBlockDialog({
    required this.author,
    required this.name,
    required this.scope,
    required this.epoch,
  });
  final UserId author;
  final String name;
  final String? scope;
  final int? epoch;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = profileActionsControllerProvider(author),
        state = ref.watch(provider),
        repo = ref.watch(dynamicRepositoryProvider);
    final current = repo?.accountScope == scope && repo?.sessionEpoch == epoch;
    return PopScope(
      canPop: !state.busy,
      child: AlertDialog(
        title: const Text('Chặn chủ sở hữu UP'),
        content: SingleChildScrollView(
          child: Text(
            !current
                ? 'Tài khoản đã thay đổi, vui lòng mở lại'
                : state.message ??
                      (state.blocked == null
                          ? 'Đang đọc trạng thái danh sách đen...'
                          : state.blocked == true
                          ? 'Chủ sở hữu UP đã có trong danh sách đen'
                          : 'Bạn có chắc chắn muốn chặn $name không?'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: state.busy ? null : () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed:
                !current ||
                    state.busy ||
                    (state.blocked == null && state.message == null)
                ? null
                : () async {
                    if (state.blocked == null) {
                      await ref.read(provider.notifier).refresh();
                      return;
                    }
                    if (state.blocked != true) {
                      await ref.read(provider.notifier).setBlocked(true);
                    }
                    if (context.mounted && ref.read(provider).blocked == true) {
                      Navigator.pop(context, true);
                    }
                  },
            child: Text(state.blocked == null ? 'Làm mới trạng thái' : 'OK'),
          ),
        ],
      ),
    );
  }
}

class _DynamicReportDialog extends ConsumerStatefulWidget {
  const _DynamicReportDialog({required this.post});
  final DynamicPost post;
  @override
  ConsumerState<_DynamicReportDialog> createState() =>
      _DynamicReportDialogState();
}

class _DynamicReportDialogState extends ConsumerState<_DynamicReportDialog> {
  final _text = TextEditingController();
  int _reason = 4;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = dynamicManagementProvider(widget.post.id),
        state = ref.watch(provider);
    ref.listen(
      authControllerProvider.select(
        (a) => (
          a.status,
          a.mid,
          ref.read(dynamicRepositoryProvider)?.sessionEpoch,
        ),
      ),
      (_, _) => _text.clear(),
    );
    final locked =
        ref
            .watch(dynamicContentProvider)
            .locked[widget.post.id]
            ?.contains('report') ==
        true;
    return PopScope(
      canPop: !state.busy,
      child: DynamicFormDialog(
        title: 'Báo cáo cập nhật',
        canClose: !state.busy,
        body: ListView(
          children: [
            DropdownButtonFormField<int>(
              initialValue: _reason,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Lý do báo cáo'),
              items: [
                for (final e in const {
                  4: 'Quảng cáo thư rác',
                  8: 'Bắt đầu một cuộc chiến',
                  1: 'Khiêu dâm',
                  5: 'Công kích cá nhân',
                  3: 'Thông tin bất hợp pháp',
                  9: 'Tin đồn chính trị',
                  10: 'Tin đồn về các sự kiện xã hội',
                  12: 'Thông tin sai lệch',
                  13: 'Thông tin bất hợp pháp liên kết bên ngoài',
                  0: 'Khác (vui lòng điền mô tả)',
                }.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: state.busy || locked
                  ? null
                  : (v) => setState(() => _reason = v ?? 4),
            ),
            TextField(
              controller: _text,
              enabled: !state.busy && !locked,
              maxLength: 500,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Ghi chú thêm'),
            ),
            if (state.message case final message?) Text(message),
            if (locked) const Text('Báo cáo đã được gửi hoặc kết quả chưa được xác nhận. Vui lòng không báo cáo lại.'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: state.busy || locked
                ? null
                : () async {
                    if (_reason == 0 && _text.text.trim().isEmpty) {
                      showAppNotice(context, 'Vui lòng điền hướng dẫn báo cáo');
                      return;
                    }
                    if (await ref
                            .read(provider.notifier)
                            .report(widget.post, _reason, _text.text) &&
                        context.mounted) {
                      Navigator.pop(context);
                      showAppNotice(context, 'Đã gửi báo cáo');
                    }
                  },
            child: const Text('Gửi báo cáo'),
          ),
        ],
      ),
    );
  }
}

class DynamicPostSaveDialog extends ConsumerStatefulWidget {
  const DynamicPostSaveDialog({super.key, required this.post});
  final DynamicPost post;
  @override
  ConsumerState<DynamicPostSaveDialog> createState() =>
      _DynamicPostSaveDialogState();
}

class _DynamicPostSaveDialogState extends ConsumerState<DynamicPostSaveDialog> {
  final _key = GlobalKey();
  bool _busy = false;
  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final exporter = ref.read(imageExportServiceProvider);
      await exporter.save(await captureWidgetPng(_key));
      if (mounted) showAppNotice(context, 'Đã lưu ảnh động');
    } catch (_) {
      if (mounted) showAppNotice(context, 'Không thể lưu hình ảnh động, vui lòng thử lại sau hoặc sao chép liên kết động');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: DynamicFormDialog(
      title: 'Lưu cập nhật',
      canClose: !_busy,
      body: SingleChildScrollView(
        child: RepaintBoundary(
          key: _key,
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DynamicPostCard(post: widget.post, inDetail: true),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    Uri.https(
                      't.bilibili.com',
                      '/${widget.post.id}',
                    ).toString(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: _busy || !ref.watch(imageExportServiceProvider).supported
              ? null
              : _save,
          child: Text(_busy ? 'Đang lưu…' : 'Lưu ảnh'),
        ),
      ],
    ),
  );
}

Future<void> sharePostToMessage(
  BuildContext context,
  WidgetRef ref,
  DynamicPost post, {
  VoidCallback? onLogin,
}) async {
  if (!ref.read(authControllerProvider).isSignedIn) {
    if (onLogin == null) {
      showAppNotice(context, 'Vui lòng đăng nhập để thực hiện');
    } else {
      onLogin();
    }
    return;
  }
  final repo = ref.read(dynamicRepositoryProvider);
  final scope = repo?.accountScope, epoch = repo?.sessionEpoch;
  bool current() =>
      context.mounted &&
      repo != null &&
      repo.accountScope == scope &&
      repo.sessionEpoch == epoch;
  final user = await showAppDialog<DynamicMention>(
    context: context,
    builder: (_) => const DynamicMentionPicker(),
  );
  if (user == null || !context.mounted || !current()) return;
  final noun = post.commentTarget?.type.value == 12 ? 'Bài viết' : 'Bảng tin';
  final needsConfirmation =
      ref
          .read(dynamicContentProvider)
          .locked[post.id]
          ?.contains('share:${user.id}') ==
      true;
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Chia sẻ tới tin nhắn'),
      content: Text(
        needsConfirmation
            ? 'Kết quả cuối cùng gửi tới ${user.name} không được xác nhận. Vui lòng kiểm tra cuộc trò chuyện trước để xác nhận rằng $noun chưa được gửi và thử lại.'
            : 'Gửi $noun này tới ${user.name}?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(needsConfirmation ? 'Xác nhận chưa gửi và thử lại' : 'OK'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted || !current()) return;
  final provider = dynamicManagementProvider(post.id);
  final subscription = ref.listenManual(provider, (_, _) {});
  try {
    final success = await ref
        .read(provider.notifier)
        .shareMessage(
          post,
          UserId(user.id),
          confirmedUnsent: needsConfirmation,
        );
    if (!context.mounted || !current()) return;
    final message = success ? 'Đã gửi tới tin nhắn' : ref.read(provider).message;
    if (message != null) showAppNotice(context, message);
  } finally {
    subscription.close();
  }
}
