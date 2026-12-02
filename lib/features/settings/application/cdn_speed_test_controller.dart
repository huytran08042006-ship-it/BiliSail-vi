import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/app_failure.dart';
import '../../../domain/media_cdn.dart';
import '../../../domain/request_cancellation.dart';
import '../domain/cdn_speed_test_repository.dart';

final cdnSpeedTestRepositoryProvider = Provider<CdnSpeedTestRepository>(
  (ref) => throw UnimplementedError('CDN speed test must be provided by app'),
);

final cdnSpeedTestControllerProvider =
    NotifierProvider.autoDispose<CdnSpeedTestController, CdnSpeedTestState>(
      CdnSpeedTestController.new,
    );

final class CdnSpeedResult {
  const CdnSpeedResult({this.measurement, this.message = 'Đang chờ đo tốc độ'});
  final CdnSpeedMeasurement? measurement;
  final String message;
}

final class CdnSpeedTestState {
  const CdnSpeedTestState({
    this.running = false,
    this.results = const {},
    this.message,
  });
  final bool running;
  final Map<MediaCdnPreference, CdnSpeedResult> results;
  final String? message;
}

final class CdnSpeedTestController extends Notifier<CdnSpeedTestState> {
  RequestCancellation? _cancellation;

  @override
  CdnSpeedTestState build() {
    ref.onDispose(cancel);
    return const CdnSpeedTestState();
  }

  void cancel() {
    _cancellation?.cancel();
    _cancellation = null;
  }

  void stop() {
    cancel();
    state = CdnSpeedTestState(
      results: Map.unmodifiable({
        for (final entry in state.results.entries)
          entry.key:
              entry.value.measurement == null &&
                  ['Đang chờ đo tốc độ', 'Đang đo tốc độ…'].contains(entry.value.message)
              ? const CdnSpeedResult(message: 'Đã dừng')
              : entry.value,
      }),
      message: 'Kiểm tra tốc độ đã dừng',
    );
  }

  Future<void> start() async {
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    bool current() =>
        ref.mounted &&
        identical(_cancellation, cancellation) &&
        !cancellation.isCancelled;
    final results = {
      for (final choice in MediaCdnPreference.values)
        choice: const CdnSpeedResult(),
    };
    state = CdnSpeedTestState(
      running: true,
      results: Map.unmodifiable(results),
      message: 'Đang tải video kiểm tra tốc độ...',
    );
    try {
      final repository = ref.read(cdnSpeedTestRepositoryProvider);
      final sample = await repository.loadSample(cancellation: cancellation);
      if (!current()) return;
      final measured = <Uri, CdnSpeedResult>{};
      for (final choice in MediaCdnPreference.values) {
        if (!current()) return;
        final target = mediaCdnProbeUrl(sample.urls, choice);
        if (target == null) {
          results[choice] = const CdnSpeedResult(message: 'Video này không hỗ trợ dòng này');
        } else if (measured[target] case final cached?) {
          results[choice] = cached;
        } else {
          results[choice] = const CdnSpeedResult(message: 'Đang đo tốc độ…');
          state = CdnSpeedTestState(
            running: true,
            results: Map.unmodifiable(results),
          );
          CdnSpeedResult result;
          try {
            result = CdnSpeedResult(
              measurement: await repository.measure(
                target,
                sessionEpoch: sample.sessionEpoch,
                cancellation: cancellation,
              ),
            );
          } on AppFailure catch (failure) {
            if (failure.kind == AppFailureKind.cancelled) rethrow;
            result = CdnSpeedResult(message: failure.message);
          }
          if (!current()) return;
          results[choice] = result;
          measured[target] = result;
        }
        state = CdnSpeedTestState(
          running: true,
          results: Map.unmodifiable(results),
        );
      }
      if (current()) {
        state = CdnSpeedTestState(
          results: Map.unmodifiable(results),
          message: 'Kiểm tra tốc độ đã hoàn thành',
        );
      }
    } on AppFailure catch (failure) {
      if (current()) {
        state = CdnSpeedTestState(
          results: _settledResults(results),
          message: failure.kind == AppFailureKind.cancelled
              ? 'Tài khoản đã thay đổi, vui lòng kiểm tra lại tốc độ'
              : failure.message,
        );
      }
    } catch (_) {
      if (current()) {
        state = CdnSpeedTestState(
          results: _settledResults(results),
          message: 'Kiểm tra tốc độ không thành công, vui lòng thử lại',
        );
      }
    }
  }

  Map<MediaCdnPreference, CdnSpeedResult> _settledResults(
    Map<MediaCdnPreference, CdnSpeedResult> results,
  ) => Map.unmodifiable({
    for (final entry in results.entries)
      entry.key:
          entry.value.measurement == null &&
              ['Đang chờ đo tốc độ', 'Đang đo tốc độ…'].contains(entry.value.message)
          ? const CdnSpeedResult(message: 'Chưa đo được tốc độ')
          : entry.value,
  });
}
