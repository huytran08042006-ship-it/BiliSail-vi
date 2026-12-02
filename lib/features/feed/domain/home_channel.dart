/// Public home destinations; unsupported services keep their own empty state.
enum HomeChannel {
  recommended('Đề xuất'),
  popular('Phổ biến'),
  dynamic('Bảng tin'),
  videoDynamic('Cập nhật video'),
  live('Live'),
  bangumi('Anime'),
  guochuang('Hoạt hình nội địa'),
  cinema('Phòng chiếu'),
  categories('Danh mục'),
  ranking('Bảng xếp hạng'),
  watchLater('Xem sau'),
  favorites('Bộ sưu tập của tôi');

  const HomeChannel(this.label);
  final String label;

  static final primaryValues = List<HomeChannel>.unmodifiable(
    values.where((channel) => channel != ranking),
  );

  bool get hasVideoFeed => switch (this) {
    recommended || popular || categories || ranking => true,
    _ => false,
  };

  bool get requiresAccount => switch (this) {
    dynamic || videoDynamic || watchLater || favorites => true,
    _ => false,
  };

  List<String> get sections => switch (this) {
    popular => const ['Phổ biến toàn diện', 'Phải xem hàng tuần', 'Việc cần làm khi vào trang web', 'Bảng xếp hạng'],
    dynamic => const ['Tất cả', 'Video', 'Bài đăng ảnh'],
    videoDynamic => const ['Video mới nhất'],
    bangumi => const ['Đề xuất', 'Lịch phát sóng', 'Chỉ số kịch', 'Anime đang theo dõi'],
    guochuang => const ['Đề xuất', 'Lịch phát sóng', 'Chỉ số Guochuang', 'Anime đang theo dõi'],
    live => const ['Live đề xuất', 'Người tôi theo dõi', 'Lịch sử xem'],
    cinema => const ['Đề xuất', 'Phim lẻ', 'Phim truyền hình', 'Phim tài liệu', 'Show giải trí'],
    watchLater => const ['Tất cả', 'Chưa xem hết'],
    favorites => const ['Bộ sưu tập mặc định', 'Bộ sưu tập tôi tạo', 'Bộ sưu tập và đăng ký của tôi', 'Anime đang theo dõi', 'Phim đang theo dõi'],
    _ => const [],
  };
}
