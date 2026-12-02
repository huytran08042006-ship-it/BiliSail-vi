import '../../support/material_tooltip_finder.dart';

import 'dart:async';
import 'dart:convert';

import 'package:bilisail/domain/request_cancellation.dart';
import 'package:bilisail/domain/app_failure.dart';
import 'package:bilisail/shared/ui/app_notice.dart';
import 'package:bilisail/features/auth/application/auth_controller.dart';
import 'package:bilisail/features/messages/application/message_center_controller.dart';
import 'package:bilisail/features/messages/application/message_image_picker.dart';
import 'package:bilisail/features/messages/application/messages_controller.dart';
import 'package:bilisail/features/messages/domain/message_center_repository.dart';
import 'package:bilisail/features/messages/domain/message_composer.dart';
import 'package:bilisail/features/messages/domain/message_repository.dart';
import 'package:bilisail/features/messages/presentation/message_rich_text.dart';
import 'package:bilisail/features/messages/presentation/messages_screen.dart';
import 'package:bilisail/features/messages/presentation/private_message_image.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'message_fakes.dart';

void main() {
  Future<ProviderContainer> mount(
    WidgetTester tester,
    _RichMessages messages,
    _CenterFake center, {
    double width = 390,
    Future<MessageLocalImage?> Function()? picker,
    bool workspaceScope = false,
    ValueNotifier<bool>? pageVisible,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = AuthFake();
    addTearDown(auth.stream.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          messageRepositoryProvider.overrideWithValue(messages),
          messageCenterRepositoryProvider.overrideWithValue(center),
          messageImagePickerProvider.overrideWithValue(
            ({int? viewId}) async => picker == null ? null : picker(),
          ),
        ],
        child: MaterialApp(
          builder: AppNoticeHost.builder,
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable:
                  pageVisible ?? const AlwaysStoppedAnimation(true),
              builder: (_, visible, _) => !visible
                  ? const SizedBox.shrink()
                  : workspaceScope
                  ? ProviderScope(
                      // Match the controller scope used by workspace pages.
                      overrides: [
                        messagesControllerProvider.overrideWith(
                          MessagesController.new,
                        ),
                      ],
                      child: const MessagesScreen(),
                    )
                  : const MessagesScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(MessagesScreen)),
    );
  }

  testWidgets('outer actions expose native message settings and contacts', (
    tester,
  ) async {
    final center = _CenterFake();
    await mount(tester, _RichMessages(), center);
    expect(findMaterialTooltip('Làm mới tin nhắn'), findsNothing);
    expect(findMaterialTooltip('官方消息页'), findsNothing);
    await tester.tap(findMaterialTooltip('Thêm thao tác nhắn tin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cài đặt tin nhắn'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButton<int>), findsNWidgets(2));
    expect(find.text('Lời nhắc tin nhắn'), findsOneWidget);
    await tester.tap(find.text('Đóng').last);
    await tester.pumpAndSettle();
    await tester.tap(findMaterialTooltip('Thêm thao tác nhắn tin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Danh bạ'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có bản ghi nào'), findsOneWidget);
    expect(center.peopleKind, MessagePeopleKind.contacts);
  });

  for (final other in [false, true]) {
    testWidgets('chat report validates description only for other=$other', (
      tester,
    ) async {
      final center = _CenterFake();
      await mount(tester, _RichMessages(), center, workspaceScope: true);
      await tester.tap(find.text('测试会话'));
      await tester.pumpAndSettle();
      await tester.tap(findMaterialTooltip('Cài đặt trò chuyện'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Báo cáo cuộc trò chuyện'));
      await tester.tap(find.text('Báo cáo cuộc trò chuyện'));
      await tester.pumpAndSettle();
      if (other) {
        await tester.tap(find.byType(DropdownButton<int>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Khác').last);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Gửi báo cáo'));
      await tester.pumpAndSettle();
      if (other) {
        expect(center.reports, isEmpty);
        expect(find.text('Vui lòng cung cấp thêm lời giải thích khi chọn "Khác"'), findsOneWidget);
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog).last,
            matching: find.byType(TextField),
          ),
          '补充具体情况',
        );
        await tester.tap(find.text('Gửi báo cáo'));
        await tester.pumpAndSettle();
        expect(center.reports, [(0, '补充具体情况')]);
      } else {
        expect(center.reports, [(4, 'Quảng cáo làm phiền')]);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'batch read confirms the precise loaded range before submitting',
    (tester) async {
      final center = _CenterFake();
      await mount(tester, _RichMessages(), center);
      await tester.tap(findMaterialTooltip('Tin nhắn riêng tư đã được tải và đọc chỉ bằng một cú nhấp chuột'));
      await tester.pumpAndSettle();
      expect(center.acknowledgements, isEmpty);
      expect(find.textContaining('1 个已加载会话'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
      await tester.pumpAndSettle();
      expect(center.acknowledgements.map((entry) => entry.id), [
        conversation.id,
      ]);
      expect(find.text('已将 1 个已加载私信会话标为已读'), findsOneWidget);
    },
  );

  testWidgets(
    'chat uses one narrow header and settings continue working after pinning',
    (tester) async {
      final center = _CenterFake();
      final messages = _RichMessages();
      final container = await mount(
        tester,
        messages,
        center,
        workspaceScope: true,
      );
      await tester.tap(find.text('测试会话'));
      await tester.pumpAndSettle();
      expect(find.text('Tin nhắn của tôi'), findsNothing);
      expect(findMaterialTooltip('Người theo dõi mới'), findsNothing);
      expect(findMaterialTooltip('刷新会话'), findsNothing);
      expect(findMaterialTooltip('Đánh dấu là đã đọc'), findsNothing);
      await tester.tap(findMaterialTooltip('Cài đặt trò chuyện'));
      await tester.pumpAndSettle();
      expect(find.text('UID 2'), findsOneWidget);
      await tester.tap(find.widgetWithText(SwitchListTile, 'Ghim hội thoại'));
      await tester.pumpAndSettle();
      expect(messages.pins, 1);
      expect(
        container.read(messagesControllerProvider).selected?.pinned,
        isTrue,
      );
      expect(
        tester
            .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Ghim hội thoại'))
            .value,
        isTrue,
      );
      await tester.tap(find.widgetWithText(SwitchListTile, 'Nhận nội dung đẩy'));
      await tester.pumpAndSettle();
      expect(center.pushWrites, 1);
      await tester.tap(find.widgetWithText(SwitchListTile, 'Thêm vào danh sách chặn'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
      await tester.pumpAndSettle();
      expect(center.blockWrites, 1);
    },
  );

  testWidgets(
    'manual read in chat settings disables during thread pagination',
    (tester) async {
      final messages = _RichMessages();
      final container = await mount(
        tester,
        messages,
        _CenterFake(),
        workspaceScope: true,
      );
      await tester.tap(find.text('测试会话'));
      await tester.pumpAndSettle();
      messages.threadPending = Completer<MessagePage<PrivateMessage>>();
      final pending = container
          .read(messagesControllerProvider.notifier)
          .loadThread();
      await tester.pump();
      await tester.tap(findMaterialTooltip('Cài đặt trò chuyện'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      final tile = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'Đánh dấu là đã đọc'),
      );
      expect(tile.onTap, isNull);
      messages.threadPending!.complete(
        const MessagePage([privateMessage], hasMore: false),
      );
      await pending;
      await tester.pumpAndSettle();
    },
  );

  for (final width in [390.0, 1440.0]) {
    testWidgets('chat settings manage the owning workspace page at $width', (
      tester,
    ) async {
      final messages = _RichMessages();
      final center = _CenterFake();
      final container = await mount(
        tester,
        messages,
        center,
        width: width,
        workspaceScope: true,
      );
      await tester.tap(find.text('测试会话'));
      await tester.pumpAndSettle();
      await tester.tap(findMaterialTooltip('Cài đặt trò chuyện'));
      await tester.pumpAndSettle();

      for (final value in [true, false]) {
        await tester.tap(find.widgetWithText(SwitchListTile, 'Ghim hội thoại'));
        await tester.pumpAndSettle();
        expect(messages.pinnedValue, value);
        expect(
          container.read(messagesControllerProvider).selected?.pinned,
          value,
        );
        expect(
          tester
              .widget<SwitchListTile>(
                find.widgetWithText(SwitchListTile, 'Ghim hội thoại'),
              )
              .value,
          value,
        );
        await tester.tap(find.widgetWithText(SwitchListTile, 'Tắt thông báo'));
        await tester.pumpAndSettle();
        expect(messages.mutedValue, value);
        expect(
          container.read(messagesControllerProvider).selected?.muted,
          value,
        );
        expect(
          tester
              .widget<SwitchListTile>(
                find.widgetWithText(SwitchListTile, 'Tắt thông báo'),
              )
              .value,
          value,
        );
      }
      expect(messages.pins, 2);
      expect(messages.mutes, 2);

      final marks = messages.marks;
      await tester.tap(find.widgetWithText(ListTile, 'Đánh dấu là đã đọc'));
      await tester.pumpAndSettle();
      expect(messages.marks, marks + 1);
      messages.messages = const [];
      await tester.tap(find.widgetWithText(ListTile, 'Tải lại phiên'));
      await tester.pumpAndSettle();
      expect(container.read(messagesControllerProvider).thread.items, isEmpty);

      await tester.ensureVisible(find.text('Xóa phiên hiện tại'));
      await tester.tap(find.text('Xóa phiên hiện tại'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Hủy'));
      await tester.pumpAndSettle();
      expect(messages.removals, 0);
      await tester.tap(find.text('Xóa phiên hiện tại'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
      await tester.pumpAndSettle();
      expect(messages.removals, 1);
      expect(container.read(messagesControllerProvider).selected, isNull);
      expect(
        container.read(messagesControllerProvider).inbox.items.map((e) => e.id),
        [otherConversation.id],
      );
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('chat settings show failures and disable pending management', (
    tester,
  ) async {
    final messages = _RichMessages()
      ..managementFailure = const AppFailure(AppFailureKind.timeout, 'timeout');
    final container = await mount(
      tester,
      messages,
      _CenterFake(),
      workspaceScope: true,
    );
    await tester.tap(find.text('测试会话'));
    await tester.pumpAndSettle();
    await tester.tap(findMaterialTooltip('Cài đặt trò chuyện'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SwitchListTile, 'Ghim hội thoại'));
    await tester.pumpAndSettle();
    expect(messages.pins, 1);
    expect(
      container.read(messagesControllerProvider).selected?.pinned,
      isFalse,
    );
    final scrollable = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(Scrollable),
    );
    final errorMessage = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.textContaining('尚未确认'),
    );
    await tester.scrollUntilVisible(errorMessage, 250, scrollable: scrollable);
    expect(errorMessage, findsOneWidget);
    final pending = messages.managementPending = Completer<void>();
    messages.managementFailure = null;
    await tester.scrollUntilVisible(
      find.widgetWithText(SwitchListTile, 'Tắt thông báo'),
      -250,
      scrollable: scrollable,
    );
    await tester.tap(find.widgetWithText(SwitchListTile, 'Tắt thông báo'));
    await tester.pump();
    expect(
      tester
          .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Ghim hội thoại'))
          .onChanged,
      isNull,
    );
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'Tải lại phiên')).onTap,
      isNull,
    );
    pending.complete();
    await tester.pumpAndSettle();
    expect(messages.mutes, 1);
    expect(container.read(messagesControllerProvider).selected?.muted, isTrue);
  });

  for (final removePage in [false, true]) {
    for (final block in [false, true]) {
      testWidgets(
        'chat confirmation rejects stale origin: removed=$removePage block=$block',
        (tester) async {
          final messages = _RichMessages();
          final center = _CenterFake();
          final visible = ValueNotifier(true);
          addTearDown(visible.dispose);
          await mount(
            tester,
            messages,
            center,
            workspaceScope: true,
            pageVisible: visible,
          );
          await tester.tap(find.text('测试会话'));
          await tester.pumpAndSettle();
          await tester.tap(findMaterialTooltip('Cài đặt trò chuyện'));
          await tester.pumpAndSettle();
          final target = block ? 'Thêm vào danh sách chặn' : 'Xóa phiên hiện tại';
          await tester.ensureVisible(find.text(target));
          await tester.tap(find.text(target));
          await tester.pumpAndSettle();
          if (removePage) {
            visible.value = false;
            await tester.pump();
          } else {
            messages.sessionEpoch++;
          }
          await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
          await tester.pumpAndSettle();
          expect(messages.removals, 0);
          expect(center.blockWrites, 0);
          expect(tester.takeException(), isNull);
          await tester.tap(find.widgetWithText(TextButton, 'Đóng'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('emote selection inserts the token at the draft cursor', (
    tester,
  ) async {
    final messages = _RichMessages();
    await mount(tester, messages, _CenterFake());
    await tester.tap(find.text('测试会话'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '你好');
    await tester.tap(findMaterialTooltip('Biểu cảm tin nhắn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('[微笑]'));
    await tester.pumpAndSettle();
    expect(find.text('你好[微笑]'), findsOneWidget);
    expect(messages.sends, 0);
  });

  testWidgets(
    'selecting an image previews it and sends only after explicit action',
    (tester) async {
      final messages = _RichMessages();
      final image = MessageLocalImage(
        bytes: base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
        ),
        mimeType: 'image/png',
      );
      await mount(tester, messages, _CenterFake(), picker: () async => image);
      await tester.tap(find.text('测试会话'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '仍保留的文字草稿');
      await tester.tap(findMaterialTooltip('Chọn ảnh tin nhắn riêng tư'));
      await tester.pumpAndSettle();
      expect(messages.imageSends, 0);
      expect(find.text('Hình ảnh sẽ được gửi riêng'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Gửi ảnh'));
      await tester.pumpAndSettle();
      expect(messages.imageSends, 1);
      expect(messages.sends, 0);
      expect(find.text('仍保留的文字草稿'), findsOneWidget);
      expect(find.text('Hình ảnh sẽ được gửi riêng'), findsNothing);
    },
  );

  testWidgets(
    'inline emotes are private images and only trusted links become actions',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessageRichText(
              text: '[微笑] [未知] https://www.bilibili.com/video/BV1xx411c7mD https://example.test/other',
              emotes: {'[微笑]': Uri.https('example.test', '/emote.png')},
              onOpenTarget: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PrivateMessageImage), findsOneWidget);
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byType(MessageRichText),
          matching: find.byWidgetPredicate(
            (widget) => widget is Text && widget.textSpan != null,
          ),
        ),
      );
      final spans = (text.textSpan as TextSpan).children!;
      expect(
        spans.whereType<TextSpan>().where(
          (span) => span.recognizer is TapGestureRecognizer,
        ),
        hasLength(1),
      );
      expect(
        spans.whereType<TextSpan>().map((span) => span.text).join(),
        contains('[未知]'),
      );
    },
  );
}

class _RichMessages extends ManagementMessageRepositoryFake
    implements MessageComposeRepository {
  int imageSends = 0;
  @override
  Future<List<MessageEmotePackage>> emotes({
    required RequestCancellation cancellation,
  }) async => const [
    MessageEmotePackage('基础表情', [MessageEmote('[微笑]', null)]),
  ];
  @override
  Future<void> sendImage(
    InboxEntry entry,
    MessageLocalImage image, {
    required RequestCancellation cancellation,
  }) async {
    imageSends++;
  }
}

class _CenterFake extends Fake implements MessageCenterRepository {
  final reports = <(int, String)>[];
  @override
  Future<void> reportConversation(
    InboxEntry entry,
    int reason,
    String text, {
    required RequestCancellation cancellation,
  }) async {
    reports.add((reason, text));
  }

  @override
  String get accountScope => 'user:1';
  @override
  int get sessionEpoch => 1;
  int pushWrites = 0, blockWrites = 0;
  MessagePeopleKind? peopleKind;
  List<InboxEntry> acknowledgements = [];
  @override
  Future<MessageCenterSettings> settings({
    required RequestCancellation cancellation,
  }) async => const MessageCenterSettings({
    MessageSetting.notification: 1,
    MessageSetting.reply: 0,
  });
  @override
  Future<ChatMessageSettings> chatSettings(
    InboxEntry entry, {
    required RequestCancellation cancellation,
  }) async => ChatMessageSettings(
    entryId: entry.id,
    contentPush: true,
    showContentPush: true,
    blocked: false,
  );
  @override
  Future<void> setContentPush(
    InboxEntry entry,
    bool enabled, {
    required RequestCancellation cancellation,
  }) async {
    pushWrites++;
  }

  @override
  Future<void> setBlocked(
    InboxEntry entry,
    bool blocked, {
    required RequestCancellation cancellation,
  }) async {
    blockWrites++;
  }

  @override
  Future<MessagePage<MessagePerson>> people(
    MessagePeopleKind kind, {
    String? cursor,
    required RequestCancellation cancellation,
  }) async {
    peopleKind = kind;
    return const MessagePage([], hasMore: false);
  }

  @override
  Future<MarkPrivateReadResult> markAllPrivateRead(
    List<InboxEntry> entries, {
    required RequestCancellation cancellation,
  }) async {
    acknowledgements = entries;
    return MarkPrivateReadResult(
      requested: entries.length,
      acknowledged: entries.length,
    );
  }
}
