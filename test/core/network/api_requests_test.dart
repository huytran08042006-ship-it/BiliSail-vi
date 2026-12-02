import 'dart:async';

import 'package:bili_api/bili_api.dart';
import 'package:bilisail/core/network/api_requests.dart';
import 'package:bilisail/domain/app_failure.dart';
import 'package:bilisail/domain/request_cancellation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('risk guidance distinguishes verification from cooldown', () {
    final verification = mapApiFailure(
      const ApiFailure(
        ApiFailureCategory.rateLimited,
        'search',
        requiresVerification: true,
      ),
    );
    expect(verification.kind, AppFailureKind.rateLimited);
    expect(verification.message, contains('Xác minh bảo mật'));
    final cooldown = mapApiFailure(
      const ApiFailure(
        ApiFailureCategory.rateLimited,
        'weekly',
        retryAfter: Duration(seconds: 30),
      ),
    );
    expect(cooldown.message, allOf(contains('风控'), contains('31 秒')));
    final coin = mapApiFailure(
      const ApiFailure(
        ApiFailureCategory.rateLimited,
        'video_coin',
        businessCode: -401,
        requiresVerification: true,
      ),
    );
    expect(coin.message, 'Hiện tại, việc xác minh bảo mật tiền xu không thể hoàn tất, vui lòng thử lại sau.');
  });
  test('coin rejections show the business reason or numeric code', () {
    for (final (code, message) in [
      (-104, 'Số dư xu không đủ'),
      (34003, 'Số xu được chọn không đáp ứng giới hạn xu cho bản thảo'),
      (34005, 'Đã đạt đến giới hạn số xu cho bản thảo này'),
      (90001, '投币失败（哔哩哔哩错误码 90001）'),
    ]) {
      final failure = mapApiFailure(
        ApiFailure(
          ApiFailureCategory.unavailable,
          'video_coin',
          businessCode: code,
        ),
      );
      expect(failure.message, message);
    }
    final playback = mapApiFailure(
      const ApiFailure(ApiFailureCategory.unavailable, 'playurl'),
    );
    expect(playback.kind, AppFailureKind.playback);
  });
  test(
    'session advance cancels an old response even if transport errors',
    () async {
      final requests = ApiRequests();
      final pending = Completer<void>();
      final started = Completer<void>();
      final operation = requests.run((context) async {
        started.complete();
        await pending.future;
        throw const ApiFailure(ApiFailureCategory.network, 'fake');
      });
      await started.future;
      requests.advanceSession();
      pending.complete();
      await expectLater(
        operation,
        throwsA(
          isA<AppFailure>().having(
            (error) => error.kind,
            'kind',
            AppFailureKind.cancelled,
          ),
        ),
      );
    },
  );

  test('pre-cancelled request does not start operation', () async {
    final requests = ApiRequests();
    final cancellation = RequestCancellation()..cancel();
    var called = false;
    await expectLater(
      requests.run((_) async {
        called = true;
        return 1;
      }, cancellation: cancellation),
      throwsA(
        isA<AppFailure>().having(
          (error) => error.kind,
          'kind',
          AppFailureKind.cancelled,
        ),
      ),
    );
    expect(called, isFalse);
  });
}
