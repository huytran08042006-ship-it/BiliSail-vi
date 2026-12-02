import '../../../domain/article_address.dart';
import '../../../domain/user.dart';
import '../../../domain/video.dart';
import '../../live/domain/live_room.dart';
import '../../pgc/domain/pgc_repository.dart';

enum SearchCategory {
  all('Tổng hợp'),
  video('Video'),
  bangumi('Anime'),
  film('Phim ảnh'),
  live('Live'),
  article('Bài viết'),
  user('Người dùng');

  const SearchCategory(this.label);
  final String label;

  List<SearchOrder> get orders => switch (this) {
    all || video => const [
      SearchOrder.relevance,
      SearchOrder.views,
      SearchOrder.latest,
      SearchOrder.danmaku,
      SearchOrder.favorites,
      SearchOrder.comments,
    ],
    article => const [
      SearchOrder.relevance,
      SearchOrder.reads,
      SearchOrder.latest,
      SearchOrder.likes,
      SearchOrder.comments,
    ],
    user => const [
      SearchOrder.relevance,
      SearchOrder.fansDescending,
      SearchOrder.fansAscending,
      SearchOrder.levelDescending,
      SearchOrder.levelAscending,
    ],
    _ => const [SearchOrder.relevance],
  };
  bool get hasVideoFilters => this == all || this == video;
  bool get hasArticleFilters => this == article;
  bool get hasUserFilters => this == user;
}

enum SearchOrder {
  relevance('Sắp xếp toàn diện'),
  views('Nhiều nhấp chuột nhất'),
  latest('Mới đăng'),
  danmaku('Nhiều đập chắn nhất'),
  favorites('Nhiều lượt lưu'),
  reads('Đọc nhiều nhất'),
  likes('Thích nhất'),
  comments('Bình luận nhiều nhất'),
  fansDescending('Số lượng fan từ cao đến thấp'),
  fansAscending('Số lượng người theo dõi từ thấp đến cao'),
  levelDescending('Mức độ từ cao đến thấp'),
  levelAscending('Mức độ từ thấp đến cao');

  const SearchOrder(this.label);
  final String label;
}

enum SearchDuration {
  any('Toàn bộ thời gian'),
  underTen('Dưới 10 phút'),
  tenToThirty('10–30 phút'),
  thirtyToSixty('30–60 phút'),
  overSixty('Hơn 60 phút');

  const SearchDuration(this.label);
  final String label;
}

enum SearchUserType {
  any('Tất cả người dùng'),
  uploader('UP chủ'),
  ordinary('Người dùng thông thường'),
  verified('Người dùng được xác thực');

  const SearchUserType(this.label);
  final String label;
}

enum SearchVideoZone {
  any('Tất cả danh mục', null),
  animation('Hoạt hình', 1),
  anime('Anime', 13),
  chineseAnimation('Hoạt hình nội địa', 167),
  music('Âm nhạc', 3),
  dance('Khiêu vũ', 129),
  gaming('Game', 4),
  knowledge('Kiến thức', 36),
  technology('Công nghệ', 188),
  sports('Các môn thể thao', 234),
  cars('Xe hơi', 223),
  life('Đời sống', 160),
  food('Ẩm thực', 221),
  animals('Động vật', 217),
  remix('Remix hài', 119),
  fashion('Thời trang', 115),
  news('Thông tin', 202),
  entertainment('Giải trí', 5),
  filmAndTv('Phim ảnh', 181),
  documentary('Phim tài liệu', 177),
  movies('Phim lẻ', 23),
  television('Truyền hình', 11);

  const SearchVideoZone(this.label, this.id);
  final String label;
  final int? id;
}

enum SearchArticleZone {
  any('Tất cả danh mục', null),
  animation('Hoạt hình', 2),
  gaming('Game', 1),
  filmAndTv('Phim ảnh', 28),
  life('Đời sống', 3),
  interests('Lãi suất', 29),
  lightNovels('Tiểu thuyết nhẹ nhàng', 16),
  technology('Công nghệ', 17),
  notes('Ghi chú', 41);

  const SearchArticleZone(this.label, this.id);
  final String label;
  final int? id;
}

enum SearchPublicationPeriod {
  any('Không giới hạn'),
  day('Ngày cuối cùng'),
  week('Tuần trước'),
  halfYear('Sáu tháng qua'),
  customRange('Ngày tùy chỉnh');

  const SearchPublicationPeriod(this.label);
  final String label;
}

final class SearchPublicationRange {
  SearchPublicationRange({required DateTime start, required DateTime end})
    : start = DateTime(start.year, start.month, start.day),
      end = DateTime(end.year, end.month, end.day) {
    if (this.end.isBefore(this.start)) {
      throw ArgumentError('Publication range ends before it starts');
    }
  }

  final DateTime start;
  final DateTime end;

  @override
  bool operator ==(Object other) =>
      other is SearchPublicationRange &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

final class SearchPage {
  SearchPage({
    required List<SearchEntry> items,
    required this.hasMore,
    Map<SearchCategory, int> counts = const {},
  }) : items = List.unmodifiable(items),
       counts = Map.unmodifiable(counts);
  final List<SearchEntry> items;
  final bool hasMore;
  final Map<SearchCategory, int> counts;
}

sealed class SearchEntry {
  const SearchEntry();
  SearchCategory get category;
  String get key;
}

final class SearchVideoEntry extends SearchEntry {
  const SearchVideoEntry(this.video);
  final VideoSummary video;
  @override
  SearchCategory get category => SearchCategory.video;
  @override
  String get key => 'video:${video.id.value}';
}

final class SearchUserEntry extends SearchEntry {
  SearchUserEntry({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.signature = '',
    this.fans,
    this.videoCount,
    this.level,
    this.verifyType,
    List<VideoSummary> videos = const [],
  }) : videos = List.unmodifiable(videos);
  final UserId id;
  final String name, signature;
  final Uri? avatarUrl;
  final int? fans, videoCount, level, verifyType;
  final List<VideoSummary> videos;
  @override
  SearchCategory get category => SearchCategory.user;
  @override
  String get key => 'user:${id.value}';
}

final class SearchMediaEntry extends SearchEntry {
  const SearchMediaEntry({
    required this.id,
    required this.title,
    required this.category,
    this.coverUrl,
    this.description = '',
    this.styles = '',
    this.areas = '',
    this.updateText = '',
    this.badge = '',
    this.score,
  });
  final PgcSeasonId id;
  final String title, description, styles, areas, updateText, badge;
  final Uri? coverUrl;
  final double? score;
  @override
  final SearchCategory category;
  @override
  String get key => 'season:${id.value}';
}

final class SearchLiveEntry extends SearchEntry {
  const SearchLiveEntry({
    required this.id,
    required this.title,
    required this.author,
    this.authorId,
    this.coverUrl,
    this.area = '',
    this.online,
    this.isLive,
  });
  final RoomId id;
  final String title, author, area;
  final UserId? authorId;
  final Uri? coverUrl;
  final int? online;
  final bool? isLive;
  @override
  SearchCategory get category => SearchCategory.live;
  @override
  String get key => 'live:${id.value}';
}

final class ArticleId {
  const ArticleId(this.value);
  final String value;
}

final class SearchArticleEntry extends SearchEntry {
  const SearchArticleEntry({
    required this.id,
    required this.title,
    this.address,
    this.author = '',
    this.authorId,
    this.coverUrl,
    this.description = '',
    this.section = '',
    this.views,
    this.likes,
    this.replies,
    this.publishedAt,
  });
  final ArticleId id;
  final ArticleAddress? address;
  ArticleAddress get readAddress =>
      address ?? ArticleAddress(ArticleKind.column, id.value);
  final String title, author, description, section;
  final UserId? authorId;
  final Uri? coverUrl;
  final int? views, likes, replies;
  final DateTime? publishedAt;
  @override
  SearchCategory get category => SearchCategory.article;
  @override
  String get key => 'article:${id.value}';
}
