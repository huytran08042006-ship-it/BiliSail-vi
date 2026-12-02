import 'package:bili_mux/bili_mux.dart';

import '../../../domain/app_failure.dart';
import '../../../domain/request_cancellation.dart';
import '../domain/download_muxer.dart';
import '../domain/download_models.dart';

final class NativeDownloadMuxer implements DownloadMuxer {
  NativeDownloadMuxer({NativeMuxer? native})
    : _native = native ?? NativeMuxer();
  final NativeMuxer _native;
  @override
  bool get available => _native.available;
  @override
  Future<void> merge({
    required String videoPath,
    required String audioPath,
    required String outputPath,
    required DownloadOutput output,
    required RequestCancellation cancellation,
    required void Function(double) onProgress,
  }) async {
    final token = MuxCancellation();
    var active = true;
    // RequestCancellation is shared by queue stages; detach logically after
    // completion so a later pause cannot touch a freed native job.
    cancellation.onCancel(() {
      if (active) token.cancel();
    });
    try {
      await _native.merge(
        videoPath: videoPath,
        audioPath: audioPath,
        outputPath: outputPath,
        container: switch (output) {
          DownloadOutput.mp4 => MuxContainer.mp4,
          DownloadOutput.mkv => MuxContainer.mkv,
          DownloadOutput.separate => throw ArgumentError.value(
            output,
            'output',
          ),
        },
        cancellation: token,
        onProgress: onProgress,
      );
    } on MuxException catch (error) {
      throw switch (error.failure) {
        MuxFailure.cancelled => const AppFailure(
          AppFailureKind.cancelled,
          'Đã hủy hợp nhất',
        ),
        MuxFailure.timeout => const AppFailure(
          AppFailureKind.timeout,
          'Đã hết thời gian hợp nhất, vui lòng thử lại',
        ),
        MuxFailure.unavailable => const AppFailure(
          AppFailureKind.storage,
          'Hiện tại không thể hợp nhất âm thanh và video',
        ),
        MuxFailure.input => const AppFailure(
          AppFailureKind.protocol,
          'Định dạng âm thanh và video không được hỗ trợ hoặc tệp không đầy đủ',
        ),
        MuxFailure.verification => const AppFailure(
          AppFailureKind.storage,
          'Việc xác minh tệp đã hợp nhất không thành công và các bản nhạc gốc đã được giữ lại.',
        ),
        MuxFailure.output => const AppFailure(
          AppFailureKind.storage,
          'Không thể ghi tệp đã hợp nhất, vui lòng kiểm tra dung lượng còn lại',
        ),
        MuxFailure.internal => const AppFailure(
          AppFailureKind.storage,
          'Việc hợp nhất không thành công, bản nhạc gốc đã được giữ lại, bạn có thể thử lại',
        ),
      };
    } finally {
      active = false;
    }
  }
}
