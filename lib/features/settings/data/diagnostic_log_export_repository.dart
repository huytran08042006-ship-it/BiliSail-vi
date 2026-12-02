import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../../domain/app_failure.dart';
import '../domain/log_export_repository.dart';

final class DiagnosticLogExportRepository implements LogExportRepository {
  DiagnosticLogExportRepository({
    required this.logDirectory,
    required this.flush,
    required this.metadata,
    required this.save,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Future<Directory> Function() logDirectory;
  final Future<void> Function() flush;
  final Future<Map<String, Object?>> Function() metadata;
  final Future<String> Function(Uint8List bytes, String name) save;
  final DateTime Function() _clock;
  Future<String>? _inFlight;

  @override
  Future<String> export() => _inFlight ??= _export().whenComplete(() {
    _inFlight = null;
  });

  Future<String> _export() async {
    try {
      await flush();
      final directory = await logDirectory();
      final info = await metadata();
      final time = _clock().toUtc();
      final root = directory.path;
      final bytes = await Isolate.run(
        () => buildDiagnosticArchive(root, {
          ...info,
          'exportedAt': time.toIso8601String(),
        }),
      );
      final stamp = time.toIso8601String().replaceAll(RegExp(r'[^0-9]'), '');
      return await save(bytes, 'BiliSail-logs-$stamp-$pid.zip');
    } on AppFailure {
      rethrow;
    } on PlatformException {
      throw const AppFailure(AppFailureKind.storage, 'Xuất nhật ký không thành công, vui lòng kiểm tra vị trí lưu hoặc quyền lưu trữ và thử lại.');
    } on FileSystemException {
      throw const AppFailure(AppFailureKind.storage, 'Xuất nhật ký không thành công, vui lòng kiểm tra dung lượng lưu trữ và quyền thư mục rồi thử lại.');
    }
  }
}

/// Runs in a worker isolate; only owned JSONL logs enter the archive.
Future<Uint8List> buildDiagnosticArchive(
  String directory,
  Map<String, Object?> metadata, {
  int maxFileBytes = 512 * 1024,
  int maxTotalBytes = 8 * 1024 * 1024,
  int maxFiles = 32,
}) async {
  final archive = Archive();
  final root = Directory(directory);
  final candidates = <(File, DateTime)>[];
  var skipped = 0, totalBytes = 0, included = 0;
  final pattern = RegExp(r'^(core|playback)-\d+-\d+(\.previous)?\.log$');
  if (await root.exists()) {
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! File || !pattern.hasMatch(p.basename(entity.path))) {
        continue;
      }
      try {
        candidates.add((entity, (await entity.stat()).modified));
      } on FileSystemException {
        skipped++;
      }
    }
  }
  candidates.sort((a, b) => b.$2.compareTo(a.$2));
  for (final (file, _) in candidates) {
    if (included >= maxFiles) {
      skipped++;
      continue;
    }
    try {
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        skipped++;
        continue;
      }
      final handle = await file.open();
      late Uint8List bytes;
      try {
        bytes = await handle.read(maxFileBytes + 1);
      } finally {
        await handle.close();
      }
      if (bytes.length > maxFileBytes ||
          totalBytes + bytes.length > maxTotalBytes) {
        skipped++;
        continue;
      }
      archive.add(
        ArchiveFile.bytes(p.posix.join('logs', p.basename(file.path)), bytes),
      );
      totalBytes += bytes.length;
      included++;
    } on FileSystemException {
      skipped++;
    }
  }
  final manifest = utf8.encode(
    const JsonEncoder.withIndent('  ').convert({
      'formatVersion': 1,
      ...metadata,
      'logFiles': included,
      'skippedLogFiles': skipped,
      'uncompressedLogBytes': totalBytes,
      'maxFileBytes': maxFileBytes,
      'maxTotalBytes': maxTotalBytes,
    }),
  );
  archive.add(ArchiveFile.bytes('diagnostics.json', manifest));
  archive.add(
    ArchiveFile.string(
      'README.txt',
      'Nhật ký chẩn đoán cục bộ của BiliSail\nBao gồm hoạt động cốt lõi, ngoại lệ khung/không đồng bộ, kết quả yêu cầu API và mức tiêu thụ thời gian, sự kiện chuyển đổi tài khoản, tóm tắt hàng đợi tải xuống và sự kiện trình phát. \n'
          'Không bao gồm số nhận dạng tài khoản, cookie, mã thông báo, nội dung yêu cầu/phản hồi, thông báo ngoại lệ ban đầu, URL đầy đủ, cơ sở dữ liệu hoặc phương tiện ngoại tuyến. \n'
          'Nhật ký có giới hạn dung lượng; Diagnostics.json ghi lại thời gian xuất, phiên bản, nền tảng, số lượng tệp và số lần bỏ qua. \n'
          'Nếu không có nhật ký hoặc nhật ký bị cắt bớt thì ghi trung thực; logcat/báo cáo lỗi hệ thống và lấy mẫu hiệu suất liên tục không được bao gồm trong gói nén này. \n',
    ),
  );
  return ZipEncoder().encodeBytes(archive);
}
