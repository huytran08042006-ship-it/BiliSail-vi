import '../../../domain/request_cancellation.dart';
import '../../../domain/user.dart';
import 'message_repository.dart';

enum MessageSetting {
  notification('Lời nhắc tin nhắn', {1: 'Bật', 3: 'Đóng'}),
  receiveUnfollowed('Nhận tin nhắn từ những người chưa theo dõi', {1: 'Bật', 0: 'Đóng'}),
  foldUnfollowed('Ẩn tin nhắn từ những người không theo dõi', {1: 'Bật', 0: 'Đóng'}),
  reply('Trả lời lời nhắc tin nhắn của tôi', {0: 'Mọi người', 1: 'Người đang theo dõi', 2: 'Không nhận'}),
  mention('@Lời nhắc về tin nhắn của tôi', {0: 'Mọi người', 1: 'Người đang theo dõi', 2: 'Không nhận'}),
  like('Đã nhận được lời nhắc về tin nhắn thích', {0: 'Bật', 5: 'Đóng'}),
  smartIntercept('Chặn tin nhắn riêng tư một cách thông minh', {1: 'Bật', 0: 'Đóng'});

  const MessageSetting(this.label, this.options);
  final String label;
  final Map<int, String> options;
}

final class MessageCenterSettings {
  const MessageCenterSettings(this.values);
  final Map<MessageSetting, int> values;
}

final class ChatMessageSettings {
  const ChatMessageSettings({
    required this.entryId,
    required this.contentPush,
    required this.showContentPush,
    required this.blocked,
  });
  final String entryId;
  final bool contentPush, showContentPush, blocked;
}

enum MessagePeopleKind { fans, contacts, blocked }

enum MessageAssistantKind { up, fanGroups }

final class MarkPrivateReadResult {
  const MarkPrivateReadResult({
    required this.requested,
    required this.acknowledged,
    this.failed = 0,
    this.uncertain = false,
  });
  final int requested, acknowledged, failed;
  final bool uncertain;
  bool get complete => requested == acknowledged && failed == 0;
  String get summary => complete
      ? '$acknowledged đã tải các cuộc hội thoại tin nhắn riêng tư được đánh dấu là đã đọc'
      : 'Đã xác nhận rằng các phiên $acknowledged/$requested đã được đọc và các hoạt động tiếp theo đã bị dừng. ${không chắc chắn? '最后一次操作结果尚未确认，请刷新核对。' : '请刷新核对后再操作。'}';
}

final class MessagePerson {
  const MessagePerson({
    required this.id,
    required this.name,
    this.sign = '',
    this.avatarUrl,
  });
  final UserId id;
  final String name, sign;
  final Uri? avatarUrl;
}

final class MessageBlockedWords {
  const MessageBlockedWords(
    this.words, {
    this.limit = 200,
    this.wordLength = 20,
  });
  final List<String> words;
  final int limit, wordLength;
}

final class ClearConversationsResult {
  const ClearConversationsResult({
    required this.requested,
    required this.removed,
    this.failed = 0,
    this.uncertain = false,
  });
  final int requested, removed, failed;
  final bool uncertain;
  bool get complete => removed == requested && failed == 0;
  String get summary => complete
      ? '$removed đã xóa các cuộc trò chuyện đã xác nhận'
      : 'Việc xóa các cuộc hội thoại $removed/$requested đã được xác nhận và các hoạt động tiếp theo đã bị dừng.'
            '${uncertain ? '最后一次操作结果尚未确认，请刷新核对。' : '请刷新核对后再操作。'}';
}

abstract interface class MessageCenterRepository {
  String get accountScope;
  int get sessionEpoch;
  Future<MessageCenterSettings> settings({
    required RequestCancellation cancellation,
  });
  Future<void> setSetting(
    MessageSetting setting,
    int value, {
    required RequestCancellation cancellation,
  });
  Future<MessageBlockedWords> blockedWords({
    required RequestCancellation cancellation,
  });
  Future<void> addBlockedWord(
    String word, {
    required RequestCancellation cancellation,
  });
  Future<void> removeBlockedWord(
    String word, {
    required RequestCancellation cancellation,
  });
  Future<MessagePage<MessagePerson>> people(
    MessagePeopleKind kind, {
    String? cursor,
    required RequestCancellation cancellation,
  });
  Future<MessagePage<InboxEntry>> assistantSessions(
    MessageAssistantKind kind, {
    String? cursor,
    required RequestCancellation cancellation,
  });
  Future<ChatMessageSettings> chatSettings(
    InboxEntry entry, {
    required RequestCancellation cancellation,
  });
  Future<void> setContentPush(
    InboxEntry entry,
    bool enabled, {
    required RequestCancellation cancellation,
  });
  Future<void> setBlocked(
    InboxEntry entry,
    bool blocked, {
    required RequestCancellation cancellation,
  });
  Future<void> reportConversation(
    InboxEntry entry,
    int reason,
    String text, {
    required RequestCancellation cancellation,
  });
  Future<MarkPrivateReadResult> markAllPrivateRead(
    List<InboxEntry> entries, {
    required RequestCancellation cancellation,
  });
  Future<ClearConversationsResult> clearConversations(
    List<InboxEntry> entries, {
    required RequestCancellation cancellation,
  });
}
