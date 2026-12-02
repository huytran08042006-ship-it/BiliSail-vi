import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/user.dart';
import '../../../shared/ui/app_notice.dart';
import '../../../shared/ui/app_dialog.dart';
import '../../../shared/ui/network_avatar.dart';
import '../../auth/application/auth_controller.dart';
import '../application/message_center_controller.dart';
import '../application/messages_controller.dart';
import '../domain/message_center_repository.dart';
import '../domain/message_repository.dart';

class MessageFansButton extends ConsumerWidget {
  const MessageFansButton({super.key, this.onOpenUser});
  final ValueChanged<UserId>? onOpenUser;
  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    tooltip: 'Người theo dõi mới',
    onPressed: ref.watch(messageCenterRepositoryProvider) == null
        ? null
        : () => _showPeople(context, ref, MessagePeopleKind.fans, onOpenUser),
    icon: const Icon(Icons.person_add_alt_outlined),
  );
}

class MessageReadAllButton extends ConsumerWidget {
  const MessageReadAllButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(messageCenterRepositoryProvider) != null;
    final busy =
        enabled &&
        ref.watch(
          messageCenterControllerProvider.select((state) => state.busy),
        );
    return IconButton(
      tooltip: 'Tin nhắn riêng tư đã được tải và đọc chỉ bằng một cú nhấp chuột',
      onPressed: !enabled || busy
          ? null
          : () async {
              final state = ref.read(messagesControllerProvider);
              final entries = state.section == InboxSection.private
                  ? state.inbox.items
                        .where(
                          (entry) =>
                              entry.sessionType == 1 &&
                              entry.userId != null &&
                              entry.unread > 0 &&
                              entry.lastSequence != null,
                        )
                        .toList(growable: false)
                  : <InboxEntry>[];
              if (entries.isEmpty) {
                showAppNotice(context, 'Không có cuộc trò chuyện chưa đọc nào được xác nhận trong tin nhắn riêng tư đã tải');
                return;
              }
              final repository = ref.read(messageCenterRepositoryProvider);
              final account = (
                repository?.accountScope,
                repository?.sessionEpoch,
              );
              if (!await _confirm(
                    context,
                    'Đánh dấu tin nhắn riêng tư đã tải là đã đọc?',
                    'Các tin nhắn cuối cùng được biết đến của các phiên tải ${entries.length} sẽ được xác nhận. Tin nhắn mới chưa được tải và các danh mục tin nhắn khác không được đưa vào phạm vi này.',
                  ) ||
                  !context.mounted) {
                return;
              }
              final currentRepository = ref.read(
                messageCenterRepositoryProvider,
              );
              if (!identical(repository, currentRepository) ||
                  (
                        currentRepository?.accountScope,
                        currentRepository?.sessionEpoch,
                      ) !=
                      account) {
                return;
              }
              final latest = ref.read(messagesControllerProvider);
              final ids = entries.map((entry) => entry.id).toSet();
              final current = latest.section == InboxSection.private
                  ? latest.inbox.items
                        .where((entry) => ids.contains(entry.id))
                        .toList(growable: false)
                  : <InboxEntry>[];
              final result = await ref
                  .read(messageCenterControllerProvider.notifier)
                  .markAllPrivateRead(current);
              if (!context.mounted) return;
              await ref.read(messagesControllerProvider.notifier).refresh();
              if (context.mounted && result != null) {
                showAppNotice(context, result.summary);
              }
            },
      icon: const Icon(Icons.done_all_rounded),
    );
  }
}

enum _CenterAction { settings, clear, up, contacts, groups, refresh }

class MessageCenterMoreButton extends ConsumerWidget {
  const MessageCenterMoreButton({super.key, this.onOpenUser});
  final ValueChanged<UserId>? onOpenUser;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(messageCenterRepositoryProvider) != null;
    return PopupMenuButton<_CenterAction>(
      tooltip: 'Thêm thao tác nhắn tin',
      icon: const Icon(Icons.more_horiz_rounded),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: _CenterAction.settings,
          enabled: enabled,
          child: const Text('Cài đặt tin nhắn'),
        ),
        PopupMenuItem(
          value: _CenterAction.contacts,
          enabled: enabled,
          child: const Text('Danh bạ'),
        ),
        PopupMenuItem(
          value: _CenterAction.up,
          enabled: enabled,
          child: const Text('Trợ lý LÊN'),
        ),
        PopupMenuItem(
          value: _CenterAction.groups,
          enabled: enabled,
          child: const Text('Trợ lý câu lạc bộ người hâm mộ'),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: _CenterAction.refresh,
          child: Text('Tải lại tin nhắn'),
        ),
        PopupMenuItem(
          value: _CenterAction.clear,
          enabled: enabled,
          child: const Text('Xóa các cuộc trò chuyện tin nhắn riêng tư đã tải'),
        ),
      ],
      onSelected: (action) async {
        switch (action) {
          case _CenterAction.settings:
            unawaited(
              ref.read(messageCenterControllerProvider.notifier).loadSettings(),
            );
            await _show(context, 'Cài đặt tin nhắn', const _CenterSettings());
          case _CenterAction.contacts:
            await _showPeople(
              context,
              ref,
              MessagePeopleKind.contacts,
              onOpenUser,
            );
          case _CenterAction.up:
            await _showAssistants(context, ref, MessageAssistantKind.up);
          case _CenterAction.groups:
            await _showAssistants(context, ref, MessageAssistantKind.fanGroups);
          case _CenterAction.refresh:
            await ref.read(messagesControllerProvider.notifier).refresh();
          case _CenterAction.clear:
            await _clearLoaded(context, ref);
        }
      },
    );
  }
}

Future<void> _clearLoaded(BuildContext context, WidgetRef ref) async {
  final state = ref.read(messagesControllerProvider);
  final entries = state.section == InboxSection.private
      ? state.inbox.items
            .where((entry) => entry.canSend)
            .toList(growable: false)
      : <InboxEntry>[];
  if (entries.isEmpty) {
    showAppNotice(context, 'Vui lòng tải cuộc trò chuyện bạn muốn xóa vào danh sách tin nhắn riêng tư trước');
    return;
  }
  final repository = ref.read(messageCenterRepositoryProvider);
  final account = (repository?.accountScope, repository?.sessionEpoch);
  final confirmed = await _confirm(
    context,
    'Xóa các cuộc trò chuyện tin nhắn riêng tư đã tải?',
    'Các cuộc trò chuyện giữa một người đã tải ${entries.length} sẽ bị xóa và các tin nhắn đã gửi sẽ không bị thu hồi. Các phiên chưa được tải sẽ không bị ảnh hưởng.',
  );
  if (!confirmed || !context.mounted) return;
  final current = ref.read(messageCenterRepositoryProvider);
  if (!identical(repository, current) ||
      (current?.accountScope, current?.sessionEpoch) != account) {
    return;
  }
  final ids = entries.map((entry) => entry.id).toSet();
  final latest = ref.read(messagesControllerProvider);
  final confirmedEntries = latest.section == InboxSection.private
      ? latest.inbox.items
            .where((entry) => ids.contains(entry.id) && entry.canSend)
            .toList(growable: false)
      : <InboxEntry>[];
  final result = await ref
      .read(messageCenterControllerProvider.notifier)
      .clearConversations(confirmedEntries);
  if (!context.mounted) return;
  await ref.read(messagesControllerProvider.notifier).refresh();
  if (context.mounted && result != null) showAppNotice(context, result.summary);
}

Future<void> showConversationSettings(
  BuildContext context,
  WidgetRef ref,
  InboxEntry entry, {
  ValueChanged<UserId>? onOpenUser,
  required VoidCallback onRefresh,
  required Future<bool> Function() onMarkRead,
}) async {
  final repository = ref.read(messageRepositoryProvider);
  final account = (repository.accountScope, repository.sessionEpoch);
  final controller = ref.read(messagesControllerProvider.notifier);
  InboxEntry? resolveEntry() {
    if (!context.mounted) return null;
    final currentRepository = ref.read(messageRepositoryProvider);
    if (!identical(repository, currentRepository) ||
        (currentRepository.accountScope, currentRepository.sessionEpoch) !=
            account) {
      return null;
    }
    final selected = ref.read(messagesControllerProvider).selected;
    return selected?.id == entry.id && selected?.userId == entry.userId
        ? selected
        : null;
  }

  if (ref.read(messageCenterRepositoryProvider) != null && entry.canSend) {
    unawaited(
      ref.read(messageCenterControllerProvider.notifier).loadChat(entry),
    );
  }
  // The dialog lives above the page's ProviderScope. Observe the owning page
  // explicitly rather than creating another messages controller on Navigator.
  // A snapshot also lets the dialog finish closing after its page is disposed.
  final messages = ValueNotifier(ref.read(messagesControllerProvider));
  final subscription = ref.listenManual(
    messagesControllerProvider,
    (_, next) => messages.value = next,
  );
  try {
    await _show(
      context,
      'Cài đặt trò chuyện',
      ValueListenableBuilder<MessagesState>(
        valueListenable: messages,
        builder: (_, state, _) => _ChatSettings(
          entry: entry,
          messages: state,
          controller: controller,
          resolveEntry: resolveEntry,
          onOpenUser: onOpenUser,
          onRefresh: onRefresh,
          onMarkRead: onMarkRead,
        ),
      ),
    );
  } finally {
    subscription.close();
    messages.dispose();
  }
}

Future<void> _show(BuildContext context, String title, Widget child) =>
    showAppDialog<void>(
      context: context,
      builder: (_) => _AccountDialog(title: title, child: child),
    );

class _AccountDialog extends ConsumerWidget {
  const _AccountDialog({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(authControllerProvider.select((state) => state.mid), (
      old,
      next,
    ) {
      if (old != next) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) Navigator.of(context).maybePop();
        });
      }
    });
    return AlertDialog(
      title: Text(title),
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
      content: SizedBox(width: 520, height: 500, child: child),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}

class _CenterSettings extends ConsumerWidget {
  const _CenterSettings();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(messageCenterControllerProvider);
    final controller = ref.read(messageCenterControllerProvider.notifier);
    if (state.loadingSettings) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      children: [
        if (state.error != null)
          _Status(text: state.error!, onRetry: controller.loadSettings),
        for (final setting in MessageSetting.values)
          if (state.settings?.values[setting] case final value?)
            ListTile(
              title: Text(setting.label),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: DropdownButton<int>(
                  value: value,
                  isExpanded: true,
                  items: [
                    for (final option in setting.options.entries)
                      DropdownMenuItem(
                        value: option.key,
                        child: Text(option.value),
                      ),
                  ],
                  onChanged: state.busy
                      ? null
                      : (value) {
                          if (value != null) {
                            controller.setSetting(setting, value);
                          }
                        },
                ),
              ),
            ),
        const Divider(),
        ListTile(
          title: const Text('Danh sách chặn'),
          leading: const Icon(Icons.block_outlined),
          onTap: () =>
              _showPeople(context, ref, MessagePeopleKind.blocked, null),
        ),
        ListTile(
          title: const Text('Từ khóa chặn'),
          leading: const Icon(Icons.filter_alt_outlined),
          onTap: () {
            unawaited(controller.loadWords());
            _show(context, 'Từ ngữ chặn tin nhắn riêng tư', const _BlockedWords());
          },
        ),
        if (state.message case final message?) _Status(text: message),
      ],
    );
  }
}

class _BlockedWords extends ConsumerStatefulWidget {
  const _BlockedWords();
  @override
  ConsumerState<_BlockedWords> createState() => _BlockedWordsState();
}

class _BlockedWordsState extends ConsumerState<_BlockedWords> {
  final _word = TextEditingController();
  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(messageCenterControllerProvider);
    final controller = ref.read(messageCenterControllerProvider.notifier);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _word,
                  maxLength: state.blockedWordLength,
                  decoration: const InputDecoration(
                    labelText: 'Thêm từ chặn',
                    counterText: '',
                  ),
                ),
              ),
              TextButton(
                onPressed: state.busy
                    ? null
                    : () async {
                        if (await controller.addBlockedWord(
                              _word.text.trim(),
                            ) &&
                            mounted) {
                          _word.clear();
                        }
                      },
                child: const Text('Thêm'),
              ),
            ],
          ),
        ),
        Text('${state.blockedWords.length}/${state.blockedWordLimit}'),
        if (state.error case final error?)
          _Status(text: error, onRetry: controller.loadWords),
        Expanded(
          child: state.loadingWords
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  itemCount: state.blockedWords.length,
                  itemBuilder: (context, index) {
                    final word = state.blockedWords[index];
                    return ListTile(
                      title: Text(word),
                      trailing: IconButton(
                        tooltip: 'Xóa các từ bị chặn',
                        onPressed: state.busy
                            ? null
                            : () => controller.removeBlockedWord(word),
                        icon: const Icon(Icons.close),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

Future<void> _showPeople(
  BuildContext context,
  WidgetRef ref,
  MessagePeopleKind kind,
  ValueChanged<UserId>? onOpenUser,
) async {
  unawaited(
    ref
        .read(messageCenterControllerProvider.notifier)
        .loadPeople(kind, refresh: true),
  );
  await _show(context, switch (kind) {
    MessagePeopleKind.fans => 'Người theo dõi mới',
    MessagePeopleKind.contacts => 'Danh bạ',
    MessagePeopleKind.blocked => 'Danh sách chặn',
  }, _People(kind: kind, onOpenUser: onOpenUser));
}

class _People extends ConsumerWidget {
  const _People({required this.kind, this.onOpenUser});
  final MessagePeopleKind kind;
  final ValueChanged<UserId>? onOpenUser;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(messageCenterControllerProvider);
    final controller = ref.read(messageCenterControllerProvider.notifier);
    return Column(
      children: [
        if (state.error case final error?)
          _Status(
            text: error,
            onRetry: () => controller.loadPeople(kind, refresh: true),
          ),
        Expanded(
          child: state.loadingPeople && state.people.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : state.people.isEmpty
              ? const Center(child: Text('Chưa có bản ghi nào'))
              : ListView.builder(
                  itemCount: state.people.length,
                  itemBuilder: (context, index) {
                    final person = state.people[index];
                    return ListTile(
                      leading: NetworkAvatar(
                        url: person.avatarUrl,
                        name: person.name,
                        radius: 20,
                      ),
                      title: Text(person.name),
                      subtitle: Text(
                        person.sign.isEmpty
                            ? 'UID ${person.id.value}'
                            : person.sign,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: onOpenUser == null
                          ? null
                          : () {
                              Navigator.pop(context);
                              onOpenUser?.call(person.id);
                            },
                      trailing: TextButton(
                        onPressed: state.busy
                            ? null
                            : () async {
                                if (kind == MessagePeopleKind.blocked) {
                                  if (await _confirm(
                                        context,
                                        'Xóa khỏi danh sách đen?',
                                        'Người dùng này sẽ được phép liên hệ với bạn dựa trên cài đặt nhắn tin của bạn.',
                                      ) &&
                                      context.mounted) {
                                    await controller.unblockPerson(person);
                                  }
                                } else {
                                  Navigator.pop(context);
                                  ref
                                      .read(messagesControllerProvider.notifier)
                                      .openUserConversation(
                                        person.id,
                                        name: person.name,
                                        avatarUrl: person.avatarUrl,
                                      );
                                }
                              },
                        child: Text(
                          kind == MessagePeopleKind.blocked ? 'Bỏ khỏi danh sách chặn' : 'Gửi tin nhắn riêng tư',
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (state.peopleHasMore)
          TextButton(
            onPressed: state.loadingPeople
                ? null
                : () => controller.loadPeople(kind),
            child: const Text('Tải thêm'),
          ),
      ],
    );
  }
}

Future<void> _showAssistants(
  BuildContext context,
  WidgetRef ref,
  MessageAssistantKind kind,
) async {
  final repository = ref.read(messageRepositoryProvider);
  final account = (repository.accountScope, repository.sessionEpoch);
  unawaited(
    ref
        .read(messageCenterControllerProvider.notifier)
        .loadAssistants(kind, refresh: true),
  );
  await _show(
    context,
    kind == MessageAssistantKind.up ? 'Trợ lý LÊN' : 'Trợ lý câu lạc bộ người hâm mộ',
    _Assistants(
      kind: kind,
      onOpenConversation: (entry) {
        if (!context.mounted) return;
        final current = ref.read(messageRepositoryProvider);
        if (!identical(current, repository) ||
            (current.accountScope, current.sessionEpoch) != account) {
          return;
        }
        // Dialogs are above the workspace page's ProviderScope. Resolve this
        // controller from the caller rather than the dialog's root scope.
        final messages = ref.read(messagesControllerProvider.notifier);
        messages.selectSection(InboxSection.private);
        messages.selectConversation(entry);
      },
    ),
  );
}

class _Assistants extends ConsumerWidget {
  const _Assistants({required this.kind, required this.onOpenConversation});
  final MessageAssistantKind kind;
  final ValueChanged<InboxEntry> onOpenConversation;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(messageCenterControllerProvider);
    final controller = ref.read(messageCenterControllerProvider.notifier);
    return Column(
      children: [
        if (state.error case final error?) _Status(text: error),
        Expanded(
          child: state.loadingAssistants && state.assistants.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : state.assistants.isEmpty
              ? const Center(child: Text('Không có phiên nào có sẵn cho tài khoản hiện tại'))
              : ListView.builder(
                  itemCount: state.assistants.length,
                  itemBuilder: (context, index) {
                    final entry = state.assistants[index];
                    return ListTile(
                      leading: NetworkAvatar(
                        url: entry.avatarUrl,
                        name: entry.title,
                        radius: 20,
                      ),
                      title: Text(entry.title),
                      subtitle: Text(
                        entry.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        onOpenConversation(entry);
                      },
                    );
                  },
                ),
        ),
        TextButton(
          onPressed: state.loadingAssistants
              ? null
              : () => controller.loadAssistants(
                  kind,
                  refresh: !state.assistantsHasMore,
                ),
          child: Text(state.assistantsHasMore ? 'Tải thêm' : 'Tải lại'),
        ),
      ],
    );
  }
}

class _ChatSettings extends ConsumerWidget {
  const _ChatSettings({
    required this.entry,
    required this.messages,
    required this.controller,
    required this.resolveEntry,
    this.onOpenUser,
    required this.onRefresh,
    required this.onMarkRead,
  });
  final InboxEntry entry;
  final MessagesState messages;
  final MessagesController controller;
  final InboxEntry? Function() resolveEntry;
  final ValueChanged<UserId>? onOpenUser;
  final VoidCallback onRefresh;
  final Future<bool> Function() onMarkRead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = messages;
    final centerEnabled =
        ref.watch(messageCenterRepositoryProvider) != null && entry.canSend;
    final center = centerEnabled
        ? ref.watch(messageCenterControllerProvider)
        : null;
    final centerController = ref.read(messageCenterControllerProvider.notifier);
    final current = state.selected?.id == entry.id ? state.selected! : entry;
    final busy =
        resolveEntry() == null ||
        state.sending ||
        state.markingRead ||
        state.managingIds.contains(entry.id) ||
        (center?.busy ?? false);
    final chat = center?.chat?.entryId == entry.id ? center?.chat : null;
    return ListView(
      children: [
        ListTile(
          leading: NetworkAvatar(
            url: current.avatarUrl,
            name: current.title,
            radius: 24,
          ),
          title: Text(current.title),
          subtitle: Text('UID ${current.userId?.value ?? '—'}'),
          onTap: current.userId == null || onOpenUser == null || busy
              ? null
              : () {
                  if (resolveEntry()?.userId case final userId?) {
                    Navigator.pop(context);
                    onOpenUser?.call(userId);
                  }
                },
        ),
        if (state.supportsManagement && current.canSend) ...[
          SwitchListTile(
            title: const Text('Ghim hội thoại'),
            value: current.pinned,
            onChanged: busy
                ? null
                : (value) {
                    if (resolveEntry() case final latest?) {
                      controller.setPinned(latest, value);
                    }
                  },
          ),
          SwitchListTile(
            title: const Text('Tắt thông báo'),
            value: current.muted,
            onChanged: busy
                ? null
                : (value) {
                    if (resolveEntry() case final latest?) {
                      controller.setMuted(latest, value);
                    }
                  },
          ),
        ],
        if (center?.loadingChat ?? false) const LinearProgressIndicator(),
        if (chat != null && chat.showContentPush)
          SwitchListTile(
            title: const Text('Nhận nội dung đẩy'),
            value: chat.contentPush,
            onChanged: busy
                ? null
                : (value) {
                    if (resolveEntry() case final latest?) {
                      centerController.setContentPush(latest, value);
                    }
                  },
          ),
        if (chat != null)
          SwitchListTile(
            title: const Text('Thêm vào danh sách chặn'),
            value: chat.blocked,
            onChanged: busy
                ? null
                : (value) async {
                    if (resolveEntry() == null) return;
                    if (!value ||
                        await _confirm(
                          context,
                          'Tham gia vào danh sách đen?',
                          'Các mối quan hệ đăng ký bộ sưu tập và sau đây sẽ bị xóa và người dùng sẽ bị hạn chế tương tác với bạn hoặc xem không gian của bạn.',
                        )) {
                      if (context.mounted) {
                        if (resolveEntry() case final latest?) {
                          await centerController.setBlocked(latest, value);
                        }
                      }
                    }
                  },
          ),
        ListTile(
          leading: const Icon(Icons.done_all),
          title: const Text('Đánh dấu là đã đọc'),
          onTap: busy || state.thread.loading || state.thread.items.isEmpty
              ? null
              : () async {
                  if (resolveEntry() != null) await onMarkRead();
                },
        ),
        ListTile(
          leading: const Icon(Icons.refresh),
          title: const Text('Tải lại phiên'),
          onTap: busy
              ? null
              : () {
                  if (resolveEntry() != null) onRefresh();
                },
        ),
        if (centerEnabled)
          ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: const Text('Báo cáo cuộc trò chuyện'),
            onTap: busy
                ? null
                : () async {
                    if (resolveEntry() == null) return;
                    await _show(
                      context,
                      'Báo cáo cuộc trò chuyện',
                      _ReportConversation(resolveEntry: resolveEntry),
                    );
                  },
          ),
        if (state.supportsManagement && current.canSend)
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Xóa phiên hiện tại'),
            subtitle: const Text('Xóa khỏi danh sách cuộc trò chuyện mà không thu hồi tin nhắn đã gửi'),
            onTap: busy
                ? null
                : () async {
                    if (resolveEntry() == null) return;
                    if (await _confirm(context, 'Xóa phiên hiện tại?', 'Hành động này không thu hồi tin nhắn đã gửi.') &&
                        context.mounted) {
                      final latest = resolveEntry();
                      if (latest != null &&
                          await controller.removeConversation(latest)) {
                        if (context.mounted) Navigator.pop(context);
                      }
                    }
                  },
          ),
        if (center?.error case final error?) _Status(text: error),
        if (center?.message case final message?) _Status(text: message),
        if (state.writeMessage case final message?) _Status(text: message),
      ],
    );
  }
}

class _ReportConversation extends ConsumerStatefulWidget {
  const _ReportConversation({required this.resolveEntry});
  final InboxEntry? Function() resolveEntry;
  @override
  ConsumerState<_ReportConversation> createState() =>
      _ReportConversationState();
}

class _ReportConversationState extends ConsumerState<_ReportConversation> {
  String? _validationMessage;
  final _text = TextEditingController();
  int _reason = 4;
  static const _reasons = {
    1: 'Khiêu dâm, dung tục',
    2: 'Nhạy cảm về mặt chính trị',
    3: 'Bất hợp pháp và có hại',
    4: 'Quảng cáo làm phiền',
    5: 'Công kích cá nhân',
    6: 'Lừa đảo',
    0: 'Khác',
  };
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(messageCenterControllerProvider);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        DropdownButton<int>(
          value: _reason,
          isExpanded: true,
          items: [
            for (final reason in _reasons.entries)
              DropdownMenuItem(value: reason.key, child: Text(reason.value)),
          ],
          onChanged: state.busy
              ? null
              : (value) {
                  if (value != null) {
                    setState(() {
                      _reason = value;
                      _validationMessage = null;
                    });
                  }
                },
        ),
        TextField(
          controller: _text,
          maxLength: 160,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: 'Ghi chú thêm',
            errorText: _validationMessage,
          ),
        ),
        if (state.error case final error?) _Status(text: error),
        FilledButton(
          onPressed: state.busy
              ? null
              : () async {
                  final entry = widget.resolveEntry();
                  if (entry == null) return;
                  final details = _text.text.trim();
                  if (_reason == 0 && details.isEmpty) {
                    setState(() => _validationMessage = 'Vui lòng cung cấp thêm lời giải thích khi chọn "Khác"');
                    return;
                  }
                  if (await ref
                          .read(messageCenterControllerProvider.notifier)
                          .reportConversation(
                            entry,
                            _reason,
                            details.isEmpty
                                ? (_reasons[_reason] ?? 'Khác')
                                : details,
                          ) &&
                      context.mounted) {
                    Navigator.pop(context);
                    showAppNotice(context, 'Đã gửi báo cáo');
                  }
                },
          child: const Text('Gửi báo cáo'),
        ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.text, this.onRetry});
  final String text;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      children: [
        Text(text),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: const Text('Thử lại')),
      ],
    ),
  );
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String message,
) async =>
    await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    ) ??
    false;
