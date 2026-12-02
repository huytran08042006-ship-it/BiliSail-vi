import 'package:bili_api/bili_api.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/app_failure.dart';
import '../../domain/request_cancellation.dart';
import '../logging/core_diagnostic_log.dart';

/// Read the current account-session generation without exposing ApiRequests.
final sessionEpochProvider = Provider<int Function()>(
  (ref) =>
      () => 0,
);

/// Process-owned cancellation scope. Every account transition invalidates reads.
class ApiRequests implements ApiSessionProvider {
  ApiRequests({this.diagnostics});
  final CoreDiagnosticLog? diagnostics;
  int _epoch = 0;
  final Set<ApiCancellation> _active = {};
  final Set<RequestCancellation> _lifetimes = {};

  /// Long-lived transports must be cancelled at the same instant as HTTP reads.
  void Function() trackLifetime(RequestCancellation cancellation) {
    _lifetimes.add(cancellation);
    return () => _lifetimes.remove(cancellation);
  }

  @override
  int get sessionEpoch => _epoch;

  void advanceSession() {
    diagnostics?.record(
      CoreDiagnosticEvent.sessionChanged,
      active: _active.length,
    );
    _epoch++;
    for (final lifetime in _lifetimes.toList()) {
      lifetime.cancel();
    }
    _lifetimes.clear();
    for (final operation in _active.toList()) {
      operation.cancel();
    }
    _active.clear();
  }

  Future<T> run<T>(
    Future<T> Function(ApiRequestContext) operation, {
    RequestCancellation? cancellation,
  }) async {
    final epoch = _epoch;
    final signal = ApiCancellation();
    final detach = cancellation?.onCancel(signal.cancel);
    _active.add(signal);
    final watch = Stopwatch()..start();
    var outcome = CoreDiagnosticOutcome.success;
    Object? failure;
    try {
      if (signal.isCancelled) {
        throw const AppFailure(AppFailureKind.cancelled, 'Đã hủy yêu cầu');
      }
      final result = await operation(
        ApiRequestContext(
          cancellation: signal,
          sessionEpoch: epoch,
          deadline: DateTime.now().add(const Duration(seconds: 25)),
        ),
      );
      if (signal.isCancelled || epoch != _epoch) {
        throw const AppFailure(AppFailureKind.cancelled, 'Đã hủy yêu cầu');
      }
      return result;
    } on ApiFailure catch (error) {
      failure = mapApiFailure(error);
      outcome =
          error.category == ApiFailureCategory.cancelled ||
              signal.isCancelled ||
              epoch != _epoch
          ? CoreDiagnosticOutcome.cancelled
          : CoreDiagnosticOutcome.failed;
      if (signal.isCancelled || epoch != _epoch) {
        throw const AppFailure(AppFailureKind.cancelled, 'Đã hủy yêu cầu');
      }
      throw mapApiFailure(error);
    } catch (error) {
      failure = error;
      outcome = error is AppFailure && error.kind == AppFailureKind.cancelled
          ? CoreDiagnosticOutcome.cancelled
          : CoreDiagnosticOutcome.failed;
      rethrow;
    } finally {
      detach?.call();
      _active.remove(signal);
      diagnostics?.record(
        CoreDiagnosticEvent.requestFinished,
        error: failure,
        outcome: outcome,
        elapsed: watch.elapsed,
        active: _active.length,
      );
    }
  }
}

AppFailure mapApiFailure(ApiFailure error) => switch (error.category) {
  ApiFailureCategory.cancelled => const AppFailure(
    AppFailureKind.cancelled,
    'Đã hủy yêu cầu',
  ),
  ApiFailureCategory.timeout => const AppFailure(
    AppFailureKind.timeout,
    'Đã hết thời gian kết nối, vui lòng thử lại sau',
  ),
  ApiFailureCategory.network => const AppFailure(
    AppFailureKind.network,
    'Tạm thời không thể kết nối với Bilibili, vui lòng kiểm tra mạng và thử lại',
  ),
  ApiFailureCategory.http =>
    error.httpStatus == 404
        ? const AppFailure(AppFailureKind.notFound, 'Nội dung được yêu cầu không tồn tại')
        : (error.httpStatus ?? 0) >= 500
        ? const AppFailure(AppFailureKind.network, 'Dịch vụ tạm thời không khả dụng, vui lòng thử lại sau')
        : const AppFailure(AppFailureKind.protocol, 'Dịch vụ trả về trạng thái hiện không được hỗ trợ. Vui lòng thử lại sau.'),
  ApiFailureCategory.authentication => const AppFailure(
    AppFailureKind.authentication,
    'Cần phải đăng nhập hoặc thông tin đăng nhập hiện tại đã hết hạn',
  ),
  ApiFailureCategory.permission => AppFailure(
    AppFailureKind.permission,
    switch (error.videoAccessKind) {
      ApiVideoAccessKind.chargingExclusive =>
        'Đây là video độc quyền tính phí và tài khoản hiện tại chưa nhận được nội dung phát lại đầy đủ. Vui lòng đăng nhập vào tài khoản đã mở mức tính phí tương ứng hoặc thử lại sau khi kích hoạt trên trang web chính thức của Bilibili; để dùng thử, vui lòng truy cập trang web chính thức.',
      ApiVideoAccessKind.paid =>
        'Đây là video trả phí và tài khoản hiện tại chưa nhận được đầy đủ nội dung phát lại. Vui lòng đăng nhập vào tài khoản bạn đã mua hoặc mua trên trang web chính thức của Bilibili và thử lại; để dùng thử, vui lòng truy cập trang web chính thức.',
      _ => 'Tài khoản hiện tại không có quyền xem hoặc nội dung có giới hạn khu vực.',
    },
  ),
  ApiFailureCategory.rateLimited
      when error.requiresVerification &&
          const {
            'video_coin',
            'video_coin_app',
            'video_coin_verification',
          }.contains(error.endpointId) =>
    const AppFailure(AppFailureKind.rateLimited, 'Hiện tại, việc xác minh bảo mật tiền xu không thể hoàn tất, vui lòng thử lại sau.'),
  ApiFailureCategory.rateLimited => AppFailure(
    AppFailureKind.rateLimited,
    error.requiresVerification
        ? 'Yêu cầu yêu cầu xác minh bảo mật. Vui lòng truy cập trang web chính thức của Bilibili để hoàn tất xác minh và thử lại.'
        : error.retryAfter != null
        ? 'Yêu cầu đã kích hoạt giới hạn dòng điện hoặc kiểm soát rủi ro, vui lòng đợi ${error.retryAfter!.inSeconds + 1} giây và thử lại; nếu tình trạng này vẫn tiếp diễn, vui lòng truy cập trang web chính thức của Bilibili để kiểm tra trạng thái đăng nhập và xác minh.'
        : 'Yêu cầu đã kích hoạt giới hạn hiện tại hoặc kiểm soát rủi ro, vui lòng thử lại sau; nếu tình trạng này vẫn tiếp diễn, vui lòng truy cập trang web chính thức của Bilibili để kiểm tra trạng thái đăng nhập và xác minh.',
  ),
  ApiFailureCategory.notFound => const AppFailure(
    AppFailureKind.notFound,
    'Video không tồn tại hoặc đã bị xóa',
  ),
  ApiFailureCategory.protocol => const AppFailure(
    AppFailureKind.protocol,
    'Dịch vụ trả về dữ liệu hiện không được hỗ trợ. Vui lòng thử lại sau.',
  ),
  ApiFailureCategory.unavailable
      when const {'video_coin', 'video_coin_app'}.contains(error.endpointId) =>
    AppFailure(AppFailureKind.unknown, switch (error.businessCode) {
      -102 => 'Tài khoản đã bị khóa và không thể đầu tư tiền.',
      -104 => 'Số dư xu không đủ',
      10003 => 'Bản thảo không tồn tại và không thể chèn tiền vào.',
      34002 => 'Bạn không thể đặt tiền vào bản thảo của riêng bạn',
      34003 => 'Số xu được chọn không đáp ứng giới hạn xu cho bản thảo',
      34004 => 'Khoảng thời gian xu quá ngắn, vui lòng thử lại sau',
      34005 => 'Đã đạt đến giới hạn số xu cho bản thảo này',
      final int code => 'Nhập xu không thành công (mã lỗi Bilibili $code)',
      null => 'Việc nhập xu tạm thời không khả dụng, vui lòng thử lại sau',
    }),
  ApiFailureCategory.unavailable
      when error.endpointId == 'video_coin_verification' =>
    const AppFailure(AppFailureKind.unknown, 'Hiện tại, việc xác minh bảo mật tiền xu không thể hoàn tất, vui lòng thử lại sau.'),
  ApiFailureCategory.unavailable => const AppFailure(
    AppFailureKind.playback,
    'Nội dung hiện tại tạm thời không có, vui lòng thử lại sau',
  ),
};
