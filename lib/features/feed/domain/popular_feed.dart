enum PopularSection {
  all('Phổ biến toàn diện'),
  weekly('Phải xem hàng tuần'),
  precious('Việc cần làm khi vào trang web'),
  ranking('Bảng xếp hạng');

  const PopularSection(this.label);
  final String label;

  static PopularSection fromLabel(String? label) =>
      values.where((value) => value.label == label).firstOrNull ?? all;
}

final class PopularWeek {
  const PopularWeek({
    required this.number,
    required this.name,
    this.subject = '',
  });

  final int number;
  final String name;
  final String subject;
}
