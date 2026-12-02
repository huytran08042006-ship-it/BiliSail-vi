import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/app_failure.dart';
import '../../domain/local_image.dart';

Future<List<LocalImage>> pickLocalImages(
  int remaining, {
  ImagePicker? imagePicker,
  int? viewId,
  String label = 'Hình ảnh',
  int maxCount = LocalImage.maxCount,
}) async {
  final limit = remaining.clamp(0, maxCount.clamp(1, 18));
  if (limit == 0) return const [];
  final mobile =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  final files = mobile
      ? await (imagePicker ?? ImagePicker()).pickMultiImage(
          limit: limit,
          // Only selected image contents are needed, not the complete library
          // or extra metadata permissions on iOS.
          requestFullMetadata: false,
        )
      : defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS
      ? await _pickWindowImages(viewId)
      : await openFiles(
          acceptedTypeGroups: [
            XTypeGroup(
              label: label,
              extensions: ['jpg', 'jpeg', 'png', 'gif'],
              mimeTypes: ['image/jpeg', 'image/png', 'image/gif'],
              uniformTypeIdentifiers: [
                'public.jpeg',
                'public.png',
                'com.compuserve.gif',
              ],
            ),
          ],
        );
  if (files.length > limit) {
    throw AppFailure(AppFailureKind.storage, 'Có thể thêm tối đa hình ảnh $limit vào lần này, vui lòng chọn lại.');
  }
  final images = <LocalImage>[];
  for (final file in files) {
    if (await file.length() > LocalImage.maxBytes) {
      throw const AppFailure(AppFailureKind.storage, 'Mỗi hình ảnh không được vượt quá 10 MB');
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > LocalImage.maxBytes) {
      throw const AppFailure(AppFailureKind.storage, 'Hình ảnh trống hoặc lớn hơn 10 MB');
    }
    final mime =
        bytes.length >= 8 &&
            bytes[0] == 137 &&
            bytes[1] == 80 &&
            bytes[2] == 78 &&
            bytes[3] == 71
        ? 'image/png'
        : bytes.length >= 3 &&
              bytes[0] == 255 &&
              bytes[1] == 216 &&
              bytes[2] == 255
        ? 'image/jpeg'
        : bytes.length >= 6 &&
              String.fromCharCodes(bytes.take(6)).startsWith('GIF8')
        ? 'image/gif'
        : null;
    if (mime == null) {
      throw const AppFailure(AppFailureKind.storage, 'Vui lòng chọn hình ảnh JPG, PNG hoặc GIF');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      if (descriptor.width > 20000 ||
          descriptor.height > 20000 ||
          descriptor.width * descriptor.height > 40000000) {
        throw const AppFailure(AppFailureKind.storage, 'Kích thước hình ảnh quá lớn, vui lòng giảm và thêm nó');
      }
    } finally {
      descriptor?.dispose();
      buffer.dispose();
    }
    images.add(LocalImage(bytes, mime));
  }
  return List.unmodifiable(images);
}

const _desktopPicker = MethodChannel('bilisail/image_picker');

Future<List<XFile>> _pickWindowImages(int? viewId) async {
  if (viewId == null) {
    throw const AppFailure(AppFailureKind.storage, 'Không xác định được cửa sổ chọn ảnh, vui lòng mở lại trang');
  }
  // The desktop plugins only query the implicit view, which can be absent in
  // macOS multiview. The runner instead binds the dialog to this caller's view.
  final paths = await _desktopPicker.invokeListMethod<String>('pickImages', {
    'viewId': viewId,
  });
  if (paths == null || paths.any((path) => path.isEmpty)) {
    throw const AppFailure(AppFailureKind.storage, 'Không thể đọc hình ảnh đã chọn');
  }
  return [for (final path in paths) XFile(path)];
}
