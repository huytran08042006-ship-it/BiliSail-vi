enum PlaybackMode {
  pause('Tạm dừng sau khi chơi'),
  continuous('Phát liên tục'),
  listLoop('Vòng lặp danh sách'),
  singleLoop('Chu kỳ tập đơn');

  const PlaybackMode(this.label);
  final String label;
}
