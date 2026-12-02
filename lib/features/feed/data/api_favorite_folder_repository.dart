import 'package:bili_api/bili_api.dart';

import '../../../core/network/api_requests.dart';
import '../../../domain/app_failure.dart';
import '../../../domain/request_cancellation.dart';
import '../domain/favorite_folder_repository.dart';

final class ApiFavoriteFolderRepository implements FavoriteFolderRepository {
  ApiFavoriteFolderRepository(
    this.client,
    this.requests, {
    required String Function() accountScope,
    // ignore: prefer_initializing_formals
  }) : _accountScope = accountScope;
  final FavoriteFolderClient client;
  final ApiRequests requests;
  final String Function() _accountScope;
  @override
  String get accountScope => _accountScope();
  @override
  int get sessionEpoch => requests.sessionEpoch;

  void _check(FavoriteFolderTarget target) {
    if (!target.scope.startsWith('user:')) {
      throw const AppFailure(AppFailureKind.authentication, 'Vui lòng đăng nhập trước');
    }
    if (target.scope != accountScope) {
      throw const AppFailure(AppFailureKind.cancelled, 'Đã hủy yêu cầu');
    }
  }

  @override
  Future<FavoriteFolderInfo> load(
    FavoriteFolderTarget target,
    RequestCancellation cancellation,
  ) => requests.run((context) async {
    _check(target);
    final info = await client.load(target.id, context: context);
    _check(target);
    if (target.scope != 'user:${info.ownerMid}') {
      throw const AppFailure(AppFailureKind.permission, 'Bạn chỉ có thể sửa đổi các mục yêu thích bạn đã tạo');
    }
    return FavoriteFolderInfo(
      id: info.id,
      title: info.title,
      intro: info.intro,
      isPrivate: info.isPrivate,
    );
  }, cancellation: cancellation);

  @override
  Future<void> update(
    FavoriteFolderTarget target,
    FavoriteFolderEdit edit,
    RequestCancellation cancellation,
  ) => requests.run((context) async {
    _check(target);
    try {
      await client.update(
        target.id,
        title: edit.title,
        intro: edit.intro,
        isPrivate: edit.isPrivate,
        context: context,
      );
    } on ApiFailure catch (error) {
      if (context.cancellation?.isCancelled == true) rethrow;
      if (const {
        ApiFailureCategory.network,
        ApiFailureCategory.timeout,
        ApiFailureCategory.http,
        ApiFailureCategory.protocol,
      }.contains(error.category)) {
        throw const FavoriteFolderWriteUncertain();
      }
      if (error.category == ApiFailureCategory.permission) {
        throw const AppFailure(AppFailureKind.permission, 'Tài khoản hiện tại không thể sửa đổi mục yêu thích này');
      }
      rethrow;
    }
    _check(target);
  }, cancellation: cancellation);
}
