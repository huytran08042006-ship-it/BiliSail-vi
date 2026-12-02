/// Key names are stable storage values; Flutter key IDs never enter domain data.
enum ShortcutAction {
  playPause('Phát/tạm dừng', ['Space']),
  fullscreen('Chuyển đổi toàn màn hình', ['F', 'F11', 'Enter']),
  exitFullscreen('Thoát toàn màn hình', ['Escape']),
  fullWindow('Thu gọn/mở rộng thông tin video', ['W', 'F12']),
  seekBack('Quay lại', ['ArrowLeft']),
  seekForward('Chuyển tiếp (nhấn và giữ để tăng gấp đôi tốc độ tạm thời)', ['ArrowRight']),
  seekLarge('Đi tiếp 90 giây', ['O', 'P']),
  volumeUp('Tăng âm lượng', ['ArrowUp']),
  volumeDown('Âm lượng thấp hơn', ['ArrowDown']),
  volumeUpTen('Tăng âm lượng lên 10%', [], addedKeys: ['Shift+ArrowUp']),
  volumeDownTen('Âm lượng thấp hơn 10%', [], addedKeys: ['Shift+ArrowDown']),
  mute('Tắt tiếng/khôi phục âm lượng', []),
  danmaku('Hiển thị/ẩn đập', ['D', 'F9']),
  composeDanmaku('Đầu vào/gửi rào cản', []),
  subtitles('Bật/tắt phụ đề', ['F6']),
  slower('Giảm tốc độ phát lại', ['F1', 'Semicolon'], addedKeys: ['Shift+ArrowLeft']),
  faster('Tăng tốc độ phát lại', ['F2', 'Quote'], addedKeys: ['Shift+ArrowRight']),
  toggleRate('Chuyển sang tốc độ 1/2x', ['Ctrl+1'], appleKeys: ['Meta+1']),
  normalRate('Đặt tốc độ 1x', [], addedKeys: ['Shift+1']),
  doubleRate('Đặt tốc độ gấp 2 lần', [], addedKeys: ['Shift+2']),
  previousPart('Điểm trước P', ['Z', 'N', 'Comma'], addedKeys: ['BracketLeft']),
  nextPart('Điểm tiếp theo P', ['X', 'M', 'Period'], addedKeys: ['BracketRight']),
  likeVideo('Thích/không thích video', [], addedKeys: ['Q']),
  coinVideo('Tặng xu cho video', []),
  favoriteVideo('Lưu video', [], addedKeys: ['E']),
  shareVideo('Chia sẻ video (sao chép liên kết)', [], addedKeys: ['V']),
  toggleVideoDescription('Mở rộng/thu gọn video giới thiệu', []),
  toggleVideoComments('Bật/tắt bình luận video', [], addedKeys: ['C']),
  previousPlayback('Phát mục trước đó trong lịch sử', [], addedKeys: ['Shift+Comma']),
  nextPlayback('Phát mục tiếp theo trong lịch sử', [], addedKeys: ['Shift+Period']),
  returnToBrowser('Quay lại giao diện chính từ quá trình phát lại', [], addedKeys: ['A']),
  switchPlaybackWindow('Chuyển đổi giữa cửa sổ duyệt và cửa sổ phát lại', [], addedKeys: ['B']),
  toggleMaximized('Cửa sổ phóng to/khôi phục', [], addedKeys: ['G']),
  toggleMiniPlayer('Vào/ra cửa sổ nhỏ', [], addedKeys: ['S']),
  toggleSidebar('Thu gọn/mở rộng thanh bên', ['Ctrl+B'], appleKeys: ['Meta+B']),
  bossKey(
    'Nút ông chủ',
    ['Ctrl+Shift+Q'],
    appleKeys: ['Shift+Meta+Q'],
    desktopOnly: true,
  ),
  newTab('Tạo nhãn duyệt mới', ['Ctrl+T'], appleKeys: ['Meta+T']),
  closeTab(
    'Đóng tab hiện tại',
    ['Ctrl+W', 'MouseBack'],
    appleKeys: ['Meta+W', 'MouseBack'],
  ),
  nextTab('Chuyển sang tab tiếp theo', ['Ctrl+Tab'], appleKeys: ['Shift+Meta+BracketRight']),
  previousTab(
    'Chuyển sang tab trước',
    ['Ctrl+Shift+Tab'],
    appleKeys: ['Shift+Meta+BracketLeft'],
  ),
  refresh('Làm mới trang hiện tại', ['Ctrl+R', 'F5'], appleKeys: ['Meta+R', 'F5']);

  const ShortcutAction(
    this.label,
    this.defaultKeys, {
    this.appleKeys,
    this.addedKeys = const [],
    this.desktopOnly = false,
  });
  final String label;
  final List<String> defaultKeys;
  final List<String>? appleKeys;
  final List<String> addedKeys;
  final bool desktopOnly;

  List<String> defaultsFor({required bool useAppleDefaults}) {
    final keys = useAppleDefaults ? appleKeys ?? defaultKeys : defaultKeys;
    return addedKeys.isEmpty
        ? keys
        : List.unmodifiable([...keys, ...addedKeys]);
  }
}

enum ReservedShortcut {
  imageClose,
  imagePrevious,
  imageNext,
  imageZoomIn,
  imageZoomOut,
}

enum FeaturedPagingShortcut { previous, next }
