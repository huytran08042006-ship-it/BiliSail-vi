import 'package:bili_player/android_audio_output.dart';
import 'package:material_ui/material_ui.dart';

extension AndroidAudioOutputDescriptions on AndroidAudioOutput {
  String get driverHint => switch (driver) {
    AndroidAudioDriver.auto => 'Hãy thử OpenSL ES, AAudio, AudioTrack theo thứ tự.',
    AndroidAudioDriver.opensles => 'Đã sửa lỗi sử dụng OpenSL ES, có thể điều chỉnh các chế độ hiệu suất bên dưới.',
    AndroidAudioDriver.aaudio => 'Đã sửa lỗi sử dụng đầu ra AAudio gốc của Android.',
    AndroidAudioDriver.audiotrack => 'Đã sửa lỗi sử dụng đầu ra AudioTrack của hệ thống.',
  };

  String get modeHint => driver.mayUseOpenSl
      ? switch (mode) {
          OpenSlPerformanceMode.latency => 'Ưu tiên độ trễ thấp, hiệu ứng âm thanh hệ thống có thể bị hạn chế.',
          OpenSlPerformanceMode.none => 'Cho phép hiệu ứng âm thanh của thiết bị, bạn có thể thử khi tần số thấp bên ngoài quá thấp.',
          OpenSlPerformanceMode.latencyEffects => 'Có tính đến độ trễ thấp và hiệu ứng âm thanh hệ thống, tùy thuộc vào sự hỗ trợ của thiết bị.',
          OpenSlPerformanceMode.powerSaving => 'Ưu tiên tiết kiệm năng lượng và cho phép hiệu ứng âm thanh hệ thống.',
        }
      : 'Chỉ có hiệu lực khi thực sự sử dụng OpenSL ES.';
}

class AndroidAudioOutputSettings extends StatelessWidget {
  const AndroidAudioOutputSettings({
    super.key,
    required this.value,
    required this.onDriver,
    required this.onMode,
  });

  final AndroidAudioOutput value;
  final ValueChanged<AndroidAudioDriver> onDriver;
  final ValueChanged<OpenSlPerformanceMode> onMode;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _choice(
        'Đầu ra âm thanh',
        value.driver,
        AndroidAudioDriver.values,
        (d) => d.label,
        value.driverHint,
        onDriver,
      ),
      _choice(
        'Chế độ hiệu suất OpenSL ES',
        value.mode,
        OpenSlPerformanceMode.values,
        (m) => m.label,
        value.modeHint,
        value.driver.mayUseOpenSl ? onMode : null,
      ),
    ],
  );

  Widget _choice<T>(
    String title,
    T value,
    List<T> values,
    String Function(T) label,
    String hint,
    ValueChanged<T>? change,
  ) => ListTile(
    title: Text(title),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButton<T>(
          isExpanded: true,
          value: value,
          items: [
            for (final item in values)
              DropdownMenuItem(value: item, child: Text(label(item))),
          ],
          onChanged: change == null
              ? null
              : (item) {
                  if (item != null) change(item);
                },
        ),
        Text(hint),
      ],
    ),
  );
}
