import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/app_failure.dart';
import '../../../domain/request_cancellation.dart';
import 'http_download_transfer.dart';

abstract final class MobileDownloadExecution {
  static const channel = MethodChannel('dev.bilisail/background_downloads');

  static Future<void> setActive(
    bool active,
    Future<void> Function() onTimeout,
  ) async {
    channel.setMethodCallHandler(
      active
          ? (call) async {
              if (call.method == 'timeout') await onTimeout();
            }
          : null,
    );
    try {
      await channel.invokeMethod<void>('setActive', active);
    } on MissingPluginException {
      if (active) throw const AppFailure(AppFailureKind.unknown, 'Dịch vụ tải xuống nền không khả dụng');
    } on PlatformException {
      throw const AppFailure(AppFailureKind.permission, 'Hệ thống không cho phép tải xuống nền. Vui lòng quay lại ứng dụng và thử lại.');
    }
  }
}

final class IosBackgroundTransfer implements BackgroundTrackTransfer {
  const IosBackgroundTransfer();

  static int _nextId = 0;

  @override
  bool get inBackground => switch (WidgetsBinding.instance.lifecycleState) {
    AppLifecycleState.hidden || AppLifecycleState.paused => true,
    _ => false,
  };

  @override
  void Function() onHide(void Function() callback) =>
      AppLifecycleListener(onHide: callback).dispose;

  @override
  Future<TrackHttpResponse> fetch(
    Uri url,
    Map<String, String> headers,
    RequestCancellation cancellation,
    DateTime? deadline,
  ) async {
    const channel = MobileDownloadExecution.channel;
    final id = ++_nextId;
    final pending = channel.invokeMapMethod<String, Object?>('fetch', {
      'id': id,
      'url': url.toString(),
      'headers': headers,
      'timeout':
          (deadline?.difference(DateTime.now()) ?? const Duration(hours: 3))
              .inSeconds
              .clamp(1, 10800),
    });
    var finished = false;
    cancellation.onCancel(() {
      if (!finished) unawaited(channel.invokeMethod<void>('cancel', id));
    });
    try {
      final response = await pending;
      if (response case {
        'file': final String path,
        'status': final int status,
        'length': final int length,
      }) {
        final file = File(path);
        return TrackHttpResponse(
          status: status,
          length: length,
          range: response['range'] as String?,
          etag: response['etag'] as String?,
          body: file.openRead(),
          stagedFile: file,
        );
      }
      throw const AppFailure(AppFailureKind.protocol, 'Phản hồi tải xuống nền không hợp lệ');
    } on PlatformException catch (error) {
      if (cancellation.isCancelled) {
        throw const AppFailure(AppFailureKind.cancelled, 'Đã hủy tải xuống');
      }
      if (error.code == 'storage') {
        throw const AppFailure(AppFailureKind.storage, 'Không thể tải xuống nền các tệp tạm thời');
      }
      if (error.code == 'request' || error.code == 'response') {
        throw const AppFailure(AppFailureKind.protocol, 'Yêu cầu hoặc phản hồi tải xuống nền không hợp lệ');
      }
      if (error.code == 'timeout') throw TimeoutException('Đã hết thời gian tải xuống nền');
      throw const SocketException('Kết nối tải xuống nền bị gián đoạn');
    } finally {
      finished = true;
    }
  }
}
