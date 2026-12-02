enum SettingsCategory {
  appearance('Ngoại hình'),
  cache('Bộ nhớ đệm'),
  recommendation('Luồng đề xuất'),
  shortcuts('Phím tắt'),
  playback('Phát'),
  danmaku('Danmaku'),
  subtitles('Phụ đề'),
  sponsorBlock('Trợ lý tua nhanh'),
  about('Giới thiệu');

  const SettingsCategory(this.label);
  final String label;

  static SettingsCategory fromName(String? name) =>
      values.where((category) => category.name == name).firstOrNull ??
      appearance;
}
