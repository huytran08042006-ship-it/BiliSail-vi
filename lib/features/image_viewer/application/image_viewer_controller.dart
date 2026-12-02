import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/presentation/public_image_variant.dart';
import '../../../core/storage/image_byte_cache.dart';
import '../../../domain/request_cancellation.dart';
import '../../../domain/image_export_service.dart';
import '../domain/original_image.dart';

final originalImageRepositoryProvider = Provider<OriginalImageRepository>(
  (ref) => throw UnimplementedError('OriginalImageRepository'),
);
final imageViewerSessionProvider = Provider<Object>((ref) => 0);
final imageExportServiceProvider = Provider<ImageExportService>(
  (ref) => const UnsupportedImageExportService(),
);
final imageViewerControllerProvider = NotifierProvider.autoDispose
    .family<ImageViewerController, ImageViewerState, ImageViewerRequest>(
      ImageViewerController.new,
    );

typedef ImageViewerPreview = ({OriginalImage image, bool isOriginal});

final class ImageViewerRequest {
  ImageViewerRequest(List<Uri> images, int index, {this.findPreview})
    : images = List.unmodifiable(images),
      initialIndex = index {
    if (this.images.isEmpty) throw ArgumentError.value(images, 'images');
  }
  final List<Uri> images;
  final int initialIndex;
  final ImageViewerPreview? Function(Uri)? findPreview;

  Uri previewSource(int index) =>
      publicImageThumbnail(images[index], width: 1280, resizeAnimated: true);
}

final class ImageViewerState {
  const ImageViewerState({
    required this.index,
    this.loading = true,
    this.image,
    this.message,
    this.exporting = false,
    this.exportMessage,
    this.originalRequested = false,
    this.isOriginal = false,
  });
  final int index;
  final bool loading;
  final OriginalImage? image;
  final String? message;
  final bool exporting;
  final String? exportMessage;
  final bool originalRequested;
  final bool isOriginal;

  ImageViewerState withExport(bool busy, [String? feedback]) =>
      ImageViewerState(
        index: index,
        loading: loading,
        image: image,
        message: message,
        exporting: busy,
        exportMessage: feedback,
        originalRequested: originalRequested,
        isOriginal: isOriginal,
      );
}

class ImageViewerController extends Notifier<ImageViewerState> {
  ImageViewerController(this.request);
  final ImageViewerRequest request;
  // Retain encoded originals for this viewer; decoded frames can be released
  // as soon as their page leaves the viewport.
  static const _originalByteBudget = 128 * 1024 * 1024;
  final _originals = <Uri, OriginalImage>{};
  int _originalBytes = 0;
  RequestCancellation? _read;
  int _generation = 0;
  bool _exporting = false;
  bool _disposed = false;

  @override
  ImageViewerState build() {
    ref.listen(imageViewerSessionProvider, (previous, next) {
      if (previous == next) return;
      ++_generation;
      _read?.cancel();
      _read = null;
      _clearOriginals();
      state = ImageViewerState(
        index: state.index,
        loading: false,
        message: 'Phiên tài khoản đã thay đổi, vui lòng tải lại hình ảnh',
        exporting: _exporting,
      );
    });
    ref.onDispose(() {
      _disposed = true;
      ++_generation;
      _read?.cancel();
      _clearOriginals();
    });
    return ImageViewerState(
      index: request.initialIndex.clamp(0, request.images.length - 1),
    );
  }

  ImageViewerPreview? cachedPreview(int index) {
    final source = request.images[index];
    final original = _originals.remove(source);
    if (original != null) {
      _originals[source] = original;
      return (image: original, isOriginal: true);
    }
    final preview = request.findPreview?.call(source);
    if (preview != null && preview.isOriginal) {
      _rememberOriginal(source, preview.image);
    }
    return preview;
  }

  void _rememberOriginal(Uri source, OriginalImage image) {
    _originalBytes -= _originals.remove(source)?.bytes.lengthInBytes ?? 0;
    _originals[source] = image;
    _originalBytes += image.bytes.lengthInBytes;
    while (_originalBytes > _originalByteBudget) {
      final oldest = _originals.remove(_originals.keys.first)!;
      _originalBytes -= oldest.bytes.lengthInBytes;
    }
  }

  void _clearOriginals() {
    _originals.clear();
    _originalBytes = 0;
  }

  Future<void> load([int? index]) => _load(index ?? state.index);

  Future<void> retry() => _load(state.index, original: state.originalRequested);

  Future<void> loadOriginal() async {
    if (state.isOriginal) return;
    await _load(state.index, original: true);
  }

  Future<void> _load(int next, {bool original = false}) async {
    if (next < 0 || next >= request.images.length) return;
    final source = request.images[next];
    final preview = request.previewSource(next);
    final canPreview = preview != source;
    final originalRequested = original || !canPreview;
    if (_read != null &&
        next == state.index &&
        (!original || state.originalRequested)) {
      return;
    }
    final cached = original ? null : cachedPreview(next);
    final repository = ref.read(originalImageRepositoryProvider);
    final automatic =
        !original &&
            cached?.isOriginal != true &&
            repository is AutomaticOriginalImageRepository
        ? repository
        : null;
    final retained = original && next == state.index
        ? state.image
        : cached?.image;
    final retainedOriginal = original && retained != null && state.isOriginal;
    _read?.cancel();
    final generation = ++_generation;
    if (cached != null && automatic == null) {
      _read = null;
      state = ImageViewerState(
        index: next,
        loading: false,
        image: cached.image,
        exporting: _exporting,
        originalRequested: cached.isOriginal,
        isOriginal: cached.isOriginal,
      );
      return;
    }
    final cancellation = RequestCancellation();
    _read = cancellation;
    state = ImageViewerState(
      index: next,
      image: retained,
      exporting: _exporting,
      originalRequested: automatic != null || originalRequested,
      isOriginal: retainedOriginal,
    );
    try {
      if (automatic != null) {
        OriginalImage? upgraded;
        try {
          upgraded = await automatic.loadAutomatically(source, cancellation);
        } on Exception {
          if (retained == null && !canPreview) rethrow;
        }
        if (generation != _generation || cancellation.isCancelled) return;
        if (upgraded != null) _rememberOriginal(source, upgraded);
        if (upgraded != null || retained != null || !canPreview) {
          state = ImageViewerState(
            index: next,
            loading: false,
            image: upgraded ?? retained,
            exporting: _exporting,
            originalRequested: true,
            isOriginal: upgraded != null,
            message: upgraded == null && retained == null
                ? 'Kích thước của hình ảnh gốc không xác định hoặc vượt quá giới hạn tải tự động. Vui lòng kiểm tra thủ công.'
                : null,
          );
          return;
        }
        state = ImageViewerState(index: next, exporting: _exporting);
      }
      final image = await repository.load(
        originalRequested ? source : preview,
        cancellation,
      );
      if (generation != _generation || cancellation.isCancelled) return;
      if (originalRequested) _rememberOriginal(source, image);
      state = ImageViewerState(
        index: next,
        loading: false,
        image: image,
        exporting: _exporting,
        originalRequested: originalRequested,
        isOriginal: originalRequested,
      );
    } catch (error) {
      if (generation != _generation || cancellation.isCancelled) return;
      if (error is ImageLoadCancelled) {
        state = ImageViewerState(
          index: next,
          loading: false,
          message: 'Đã hủy tải hình ảnh',
          exporting: _exporting,
          image: retained,
          originalRequested: originalRequested,
          isOriginal: retainedOriginal,
        );
        return;
      }
      state = ImageViewerState(
        index: next,
        loading: false,
        exporting: _exporting,
        image: retained,
        originalRequested: originalRequested,
        isOriginal: retainedOriginal,
        message: switch (error) {
          OriginalImageLimit() || ImageResponseTooLarge() =>
            '${originalRequested ? '原图' : '预览图'}Vượt quá giới hạn tải an toàn (32 MiB/khoảng 67,11 triệu pixel), vui lòng kiểm tra trên trang chính thức',
          TimeoutException() => '${originalRequested ? '原图' : '预览图'}Đã hết thời gian tải, vui lòng thử lại',
          HttpException() ||
          SocketException() => '${originalRequested ? '原图' : '预览图'}Tải xuống không thành công, vui lòng thử lại',
          _ => '${originalRequested ? '原图' : '预览图'}Không thể đọc được, vui lòng thử lại',
        },
      );
    } finally {
      if (generation == _generation) _read = null;
    }
  }

  Future<void> export({required bool save}) async {
    final image = state.image;
    if (image == null || _exporting) return;
    final generation = _generation;
    _exporting = true;
    state = state.withExport(true);
    String feedback;
    try {
      final service = ref.read(imageExportServiceProvider);
      if (save) {
        final path = await service.save(image.bytes);
        feedback = 'Đã lưu vào $path';
      } else {
        await service.copy(image.bytes);
        feedback = 'Đã sao chép hình ảnh vào bảng nhớ tạm';
      }
    } on TimeoutException {
      feedback = save ? 'Thao tác lưu đã hết thời gian chờ, vui lòng kiểm tra thư mục ảnh hệ thống trước.' : 'Thao tác sao chép đã hết thời gian chờ, vui lòng thử dán kết quả xác nhận trước.';
    } catch (_) {
      // Native errors can contain local paths; show a stable user-facing error.
      feedback = save ? 'Lưu hình ảnh không thành công, vui lòng kiểm tra quyền của thư mục và dung lượng còn lại rồi thử lại' : 'Sao chép hình ảnh không thành công, vui lòng thử lại';
    } finally {
      _exporting = false;
    }
    if (_disposed) return;
    state = state.withExport(
      false,
      generation == _generation ? feedback : null,
    );
  }
}
