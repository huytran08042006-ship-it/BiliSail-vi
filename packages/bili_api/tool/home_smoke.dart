import 'package:bili_api/bili_api.dart';

/// Manual guest-only protocol smoke. Never logs content, cookies, or URLs.
Future<void> main() async {
  final api = BiliApiClient();
  final home = HomeClient(api);
  try {
    for (final target in const [
      (channel: 'bangumi', section: 'Đề xuất'),
      (channel: 'bangumi', section: 'Lịch phát sóng'),
      (channel: 'live', section: 'Tất cả danh mục'),
      (channel: 'live', section: 'Live đề xuất'),
    ]) {
      try {
        final page = await home.load(
          channel: target.channel,
          section: target.section,
          page: 1,
          context: ApiRequestContext(
            deadline: DateTime.now().add(const Duration(seconds: 20)),
          ),
        );
        final kinds = page.items.map((entry) => entry.kind.name).toSet();
        print(
          '${target.channel}/${target.section}: code=0 '
          'count=${page.items.length} kinds=${kinds.join(',')} '
          'hasMore=${page.hasMore}',
        );
      } on ApiFailure catch (failure) {
        print(
          '${target.channel}/${target.section}: '
          'category=${failure.category.name} '
          'businessCode=${failure.businessCode} '
          'httpStatus=${failure.httpStatus}',
        );
      }
    }
  } finally {
    api.close();
  }
}
