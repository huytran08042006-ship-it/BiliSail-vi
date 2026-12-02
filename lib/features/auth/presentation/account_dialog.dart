import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../domain/user.dart';
import '../../../shared/ui/network_avatar.dart';
import '../application/auth_controller.dart';
import '../domain/auth_repository.dart';
import 'web_login_presenter.dart';
import 'password_sms_login_dialog.dart';
import '../../../shared/ui/app_dialog.dart';

class AccountDialog extends ConsumerStatefulWidget {
  const AccountDialog({super.key, this.onOpenUser, this.onSettings});
  final VoidCallback? onSettings;
  final ValueChanged<UserId>? onOpenUser;
  @override
  ConsumerState<AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends ConsumerState<AccountDialog>
    with WidgetsBindingObserver {
  late final AuthRepository _repository;
  bool _openingWeb = false;
  bool _openingPasswordSms = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _repository = ref.read(authRepositoryProvider);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_openingPasswordSms) return;
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden) &&
        _repository.current.status != AuthStatus.waitingWeb) {
      // Reading an SMS in another app is allowed while the official page waits.
      // Authentication requests and QR polling still cancel on backgrounding.
      _generation++;
      _repository.cancelSignIn();
      if (_openingWeb) setState(() => _openingWeb = false);
    }
  }

  Future<void> _openPasswordSmsLogin() async {
    if (_openingPasswordSms || _openingWeb) return;
    final controller = ref.read(authControllerProvider.notifier);
    final attempt = controller.beginPasswordSmsLogin();
    if (attempt == null) return;
    setState(() => _openingPasswordSms = true);
    try {
      await showAppDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PasswordSmsLoginDialog(attempt: attempt),
      );
    } finally {
      if (mounted) setState(() => _openingPasswordSms = false);
    }
  }

  @override
  void dispose() {
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    _repository.cancelSignIn();
    super.dispose();
  }

  Future<void> _openWebLogin() async {
    if (_openingWeb) return;
    final controller = ref.read(authControllerProvider.notifier);
    final attempt = controller.beginWebLogin();
    if (attempt == null) return;
    final generation = ++_generation;
    final presenter = ref.read(webLoginPresenterProvider);
    setState(() => _openingWeb = true);
    try {
      final cookies = await presenter(context);
      if (!mounted || generation != _generation) return;
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle == AppLifecycleState.paused ||
          lifecycle == AppLifecycleState.hidden) {
        return;
      }
      if (cookies != null) await controller.completeWebLogin(attempt, cookies);
    } finally {
      if (mounted && generation == _generation) {
        if (_repository.current.status == AuthStatus.waitingWeb) {
          controller.cancelSignIn();
        }
        setState(() => _openingWeb = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final controller = ref.read(authControllerProvider.notifier);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _generation++;
          controller.cancelSignIn();
        }
      },
      child: Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440, maxHeight: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        auth.isSignedIn ? 'Tài khoản của tôi' : 'Đăng nhập Bilibili',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    if (widget.onSettings case final open?)
                      IconButton(
                        tooltip: 'Cài đặt',
                        icon: const Icon(Icons.settings_outlined),
                        onPressed: () {
                          Navigator.pop(context);
                          open();
                        },
                      ),
                    IconButton(
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (auth.isSignedIn) ...[
                        Center(
                          child: NetworkAvatar(
                            url: auth.avatarUrl,
                            name: auth.userName ?? '',
                            radius: 30,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          auth.userName ?? 'Đã đăng nhập',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        if (UserId.tryParse(auth.mid) case final UserId id)
                          if (widget.onOpenUser != null)
                            FilledButton(
                              onPressed: () {
                                Navigator.pop(context);
                                widget.onOpenUser?.call(id);
                              },
                              child: const Text('Trang chủ cá nhân'),
                            ),
                        TextButton(
                          onPressed: controller.signOut,
                          child: const Text('Đăng xuất'),
                        ),
                      ] else ...[
                        if (auth.qrUri case final Uri uri) ...[
                          LayoutBuilder(
                            builder: (_, constraints) => Center(
                              child: ColoredBox(
                                color: Colors.white,
                                child: QrImageView(
                                  data: uri.toString(),
                                  size: min(220, constraints.maxWidth),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            auth.status == AuthStatus.waitingConfirm
                                ? 'Đã quét, vui lòng xác nhận trên điện thoại của bạn'
                                : 'Sử dụng ứng dụng khách di động Bilibili để quét',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: auth.isBusy
                                ? null
                                : controller.cancelSignIn,
                            child: const Text('Chuyển đổi phương thức đăng nhập'),
                          ),
                        ] else if (auth.status == AuthStatus.creatingQr ||
                            _openingWeb) ...[
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(32),
                              child: CircularProgressIndicator(),
                            ),
                          ),
                          if (_openingWeb)
                            const Text(
                              'Đang chờ đăng nhập trang web chính thức hoàn tất',
                              textAlign: TextAlign.center,
                            ),
                        ] else ...[
                          const Icon(Icons.qr_code_2_rounded, size: 80),
                          const SizedBox(height: 16),
                          const Text(
                            'Quét mã QR một lần để đăng nhập và sử dụng các đề xuất ứng dụng và web cho tài khoản của bạn. \nBạn cũng có thể tiếp tục xem với tư cách khách.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: auth.isBusy ? null : controller.signIn,
                            child: const Text('Nhận mã QR đăng nhập'),
                          ),
                          if (controller.passwordSmsSupported) ...[
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: auth.isBusy || _openingPasswordSms
                                  ? null
                                  : () => unawaited(_openPasswordSmsLogin()),
                              child: const Text('Đăng nhập bằng mật khẩu/SMS'),
                            ),
                          ],
                          if (ref.watch(webLoginSupportedProvider)) ...[
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: auth.isBusy
                                  ? null
                                  : () => unawaited(_openWebLogin()),
                              child: const Text('Đăng nhập trang web chính thức'),
                            ),
                          ],
                        ],
                      ],
                      if (auth.message case final String message)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Text(message, textAlign: TextAlign.center),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
