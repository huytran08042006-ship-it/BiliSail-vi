import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/ui/page_tab_style.dart';
import '../../../shared/ui/paging_tab_strip.dart';
import '../../../shared/ui/smooth_scroll_behavior.dart';
import '../../../shared/ui/state_view.dart';
import '../../../shared/ui/retained_tab_view.dart';
import '../../../shared/ui/system_font_picker.dart';
import '../../../shared/ui/danmaku_settings_controls.dart';
import '../../../shared/ui/android_audio_output_settings.dart';
import '../../../shared/ui/player_controls_mode_setting.dart';
import '../../../shared/ui/app_notice.dart';
import '../../../shared/ui/app_dialog.dart';
import '../../../shared/ui/playback_rate_options_setting.dart';
import '../application/settings_controller.dart';
import '../application/app_update_controller.dart';
import '../domain/app_update.dart';
import '../../../domain/responsive_layout_settings.dart';
import '../domain/app_settings.dart';
import '../domain/settings_category.dart';
import 'shortcut_settings_section.dart';
import 'app_icon_settings.dart';
import 'recommendation_settings_section.dart';
import 'responsive_layout_settings_controls.dart';
import 'cdn_settings_tile.dart';
import 'playback_cache_settings_tile.dart';
import 'log_export_button.dart';

const _usageNotice = <Widget>[
  Text('Ứng dụng này là khách hàng bên thứ ba của Bilibili. Video, phim, chương trình phát sóng trực tiếp, khóa học và nội dung liên quan đều đến từ Bilibili và không có liên kết chính thức.'),
  SizedBox(height: 8),
  Text('Chương trình này chỉ dành cho học tập nghiên cứu công nghệ truyền thông và lập trình.'),
  SizedBox(height: 8),
  Text('Nếu nó xâm phạm quyền và lợi ích hợp pháp của bạn, vui lòng liên hệ kịp thời với nhà phát triển và chúng tôi sẽ xử lý và xóa nội dung liên quan trong thời gian sớm nhất.'),
];

final class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.category = SettingsCategory.appearance,
    this.onCategoryChanged,
  });
  final SettingsCategory category;
  final ValueChanged<SettingsCategory>? onCategoryChanged;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

final class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late SettingsCategory _category = widget.category;
  final _categoryPages = <SettingsCategory, Widget>{};
  bool _resetting = false;
  // The retained settings page must not own the home channel strip's progress.
  late final _progress = TabPagingProgress(widget.category.index.toDouble());

  @override
  void didUpdateWidget(SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.category != widget.category) _category = widget.category;
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _selectCategory(SettingsCategory category) {
    final onChanged = widget.onCategoryChanged;
    if (onChanged == null) {
      setState(() => _category = category);
    } else {
      onChanged(category);
    }
  }

  Future<void> _resetSettings() async {
    setState(() => _resetting = true);
    try {
      final confirmed = await showAppDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Khôi phục cài đặt mặc định'),
          content: const Text(
            'Khôi phục tất cả cài đặt ứng dụng, bao gồm cả phím tắt, về mặc định cho nền tảng hiện tại và lưu chúng ngay lập tức. Tài khoản, lịch sử xem và nội dung tải xuống sẽ không bị ảnh hưởng.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Xác nhận khôi phục'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await ref.read(settingsControllerProvider.notifier).resetToDefaults();
      if (mounted) showAppNotice(context, 'Đã khôi phục cài đặt mặc định cho nền tảng hiện tại');
    } catch (_) {
      if (mounted) showAppNotice(context, 'Không khôi phục được cài đặt mặc định, vui lòng thử lại');
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final compact = constraints.maxWidth < 600 * textScale;
            final resetEnabled =
                !_resetting && ref.watch(settingsControllerProvider).hasValue;
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              // Keep the button elements mounted when resizing during export.
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Cài đặt',
                      key: const ValueKey('settings-page-title'),
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(height: 20 / 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 24),
                  if (compact)
                    IconButton(
                      key: const ValueKey('reset-settings'),
                      tooltip: 'Khôi phục cài đặt mặc định',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      onPressed: resetEnabled ? _resetSettings : null,
                      icon: const Icon(Icons.restore),
                    )
                  else
                    TextButton.icon(
                      key: const ValueKey('reset-settings'),
                      onPressed: resetEnabled ? _resetSettings : null,
                      icon: const Icon(Icons.restore),
                      label: const Text('Khôi phục cài đặt mặc định'),
                    ),
                  const SizedBox(width: 8),
                  LogExportButton(compact: compact),
                ],
              ),
            );
          },
        ),
        SizedBox(
          height: PageTabStyle.barHeight,
          child: ScrollConfiguration(
            behavior: const SmoothScrollBehavior(horizontalMouseWheel: true),
            child: SingleChildScrollView(
              key: const ValueKey('settings-category-strip'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: PagingTabStrip<SettingsCategory>(
                tabs: SettingsCategory.values,
                value: _category,
                progress: _progress,
                itemKey: (category) =>
                    ValueKey('settings-category-${category.name}'),
                buttonStyle: PageTabStyle.buttonStyle(context, fontSize: 14),
                labelBuilder: (context, category) =>
                    PageTabStyle.label(category.label),
                onSelected: _selectCategory,
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: RetainedTabView<SettingsCategory>(
            tabs: SettingsCategory.values,
            value: _category,
            viewKey: const ValueKey('settings-category-swipe'),
            progress: _progress,
            onChanged: _selectCategory,
            // Categories read settings through their own Consumer. Navigation
            // changes the selection, not the retained form's configuration.
            pageBuilder: (context, category, active) =>
                _categoryPages.putIfAbsent(
                  category,
                  () => _SettingsCategoryPage(category: category),
                ),
          ),
        ),
      ],
    );
  }
}

final class _SettingsCategoryPage extends ConsumerStatefulWidget {
  const _SettingsCategoryPage({required this.category});
  final SettingsCategory category;
  @override
  ConsumerState<_SettingsCategoryPage> createState() =>
      _SettingsCategoryPageState();
}

final class _SettingsCategoryPageState
    extends ConsumerState<_SettingsCategoryPage> {
  Future<void> _save(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        showAppNotice(context, 'Lưu cài đặt thất bại, vui lòng thử lại');
      }
    }
  }

  Widget _toggle(
    String title,
    bool value,
    Future<void> Function(bool)? save, [
    String? description,
  ]) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: description == null ? null : Text(description),
    value: value,
    onChanged: save == null ? null : (v) => _save(() => save(v)),
  );
  Widget _choices<T>(
    String title,
    T value,
    Map<T, String> choices,
    Future<void> Function(T) save, {
    bool enabled = true,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in choices.entries)
              ChoiceChip(
                label: Text(entry.value),
                selected: value == entry.key,
                onSelected: enabled
                    ? (_) => _save(() => save(entry.key))
                    : null,
              ),
          ],
        ),
      ],
    ),
  );
  Widget _slider(
    String title,
    double value,
    double min,
    double max,
    Future<void> Function(double) save, [
    String suffix = '',
    bool continuous = false,
    bool enabled = true,
    int? divisions,
  ]) => _SettingSlider(
    title: title,
    value: value,
    min: min,
    max: max,
    suffix: suffix,
    continuous: continuous,
    enabled: enabled,
    divisions: divisions,
    save: (v) => _save(() => save(v)),
  );
  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final controller = ref.read(settingsControllerProvider.notifier);
    return ListView(
      key: PageStorageKey('settings-${widget.category.name}'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        ref
            .watch(settingsControllerProvider)
            .when(
              loading: () => const StateView.loading(),
              error: (_, _) => StateView.error(
                message: 'Tải cài đặt không thành công',
                onAction: () => ref.invalidate(settingsControllerProvider),
              ),
              data: (s) => Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.category == SettingsCategory.appearance)
                        _section('Ngoại hình', [
                          AppIconSettings(value: s.appIcon),
                          _choices('Hướng ứng dụng', s.orientation, const {
                            AppOrientationPreference.automatic: 'Tự động',
                            AppOrientationPreference.portrait: 'Màn hình dọc',
                            AppOrientationPreference.landscape: 'Màn hình ngang',
                          }, controller.setOrientation),
                          const Text(
                            'Tự động: Giữ màn hình dọc khi duyệt trên thiết bị di động màn hình hẹp và các thiết bị khác sẽ điều chỉnh theo hướng hệ thống hoặc kích thước cửa sổ; Màn hình dọc hoặc ngang: Đã sửa hướng trang bình thường. Phát toàn màn hình luôn tự động chọn hướng video.',
                            style: TextStyle(fontSize: 12),
                          ),
                          _choices('Chế độ điều hướng trang', s.navigationMode, const {
                            WorkspaceNavigationMode.singlePage: 'Trang tab đơn',
                            WorkspaceNavigationMode.dualTabs: 'Trang tab kép',
                            WorkspaceNavigationMode.multipleTabs: 'Nhiều tab',
                          }, controller.setNavigationMode),
                          if (defaultTargetPlatform == TargetPlatform.android)
                            _toggle(
                              'Hoạt hình trở lại dự đoán',
                              s.predictiveBackEnabled,
                              controller.setPredictiveBackEnabled,
                              'Khi bạn xem trước trang trước bằng cử chỉ quay lại, chỉ bố cục thanh dưới cùng mới có hiệu lực; bạn vẫn có thể trở lại bình thường sau khi đóng nó.',
                            ),
                          if (s.navigationMode ==
                              WorkspaceNavigationMode.multipleTabs)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Đóng tab (có nhiều lựa chọn)'),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final (label, selected, save) in [
                                        (
                                          'Nút chuột giữa',
                                          s.closeTabOnMiddleClick,
                                          controller.setCloseTabOnMiddleClick,
                                        ),
                                        (
                                          'Nút chuột phải',
                                          s.closeTabOnRightClick,
                                          controller.setCloseTabOnRightClick,
                                        ),
                                        (
                                          'Nhấp đúp chuột',
                                          s.closeTabOnDoubleClick,
                                          controller.setCloseTabOnDoubleClick,
                                        ),
                                      ])
                                        FilterChip(
                                          label: Text(label),
                                          selected: selected,
                                          onSelected: (value) =>
                                              _save(() => save(value)),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Nhấp vào tab trên cùng bằng phương pháp bạn chọn để đóng nó; các tab được ghim không thể đóng được.',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          const Text(
                            'Android và iOS mặc định có các tab đơn và các nền tảng khác mặc định có các tab kép. Các trang tab đơn được trả về theo thứ tự truy cập và trạng thái được giữ lại khi quay lại trang phát. Các tab kép sử dụng các cửa sổ phát lại độc lập trên Windows và macOS, đồng thời chuyển đổi trình duyệt và phát lại trong ứng dụng Android và iOS. Nhiều tab có thể giữ nhiều trang. Chế độ chuyển đổi khiến trang không bị đóng. Bạn cần khởi động lại ứng dụng sau khi chuyển sang tab kép trong macOS.',
                            style: TextStyle(fontSize: 12),
                          ),
                          _choices('Chế độ thanh điều hướng', s.navigationBarMode, const {
                            NavigationBarMode.automatic: 'Tự động',
                            NavigationBarMode.bottom: 'Thanh dưới cùng',
                            NavigationBarMode.sidebar: 'Thanh bên',
                          }, controller.setNavigationBarMode),
                          const Text(
                            'Chế độ tự động chuyển thanh dưới cùng và thanh bên theo chiều rộng cửa sổ; bạn cũng có thể sử dụng cố định thanh dưới cùng hoặc thanh bên.',
                            style: TextStyle(fontSize: 12),
                          ),
                          _toggle(
                            'Hiển thị các mục nổi bật',
                            s.showFeaturedNavigation,
                            controller.setShowFeaturedNavigation,
                            'Hiển thị các mục nổi bật ở thanh dưới cùng và thanh bên.',
                          ),
                          _choices('Kiểu thanh bên', s.sidebarStyle, const {
                            SidebarStyle.automatic: 'Với chiều rộng cửa sổ',
                            SidebarStyle.expanded: 'Thanh bên đầy đủ',
                            SidebarStyle.compact: 'Biểu tượng văn bản lên xuống',
                          }, controller.setSidebarStyle),
                          const Text(
                            'Mở rộng với chế độ chiều rộng cửa sổ theo ngưỡng thấp hơn. Thanh bên có thể được rút lại ở góc trên bên trái. Khi thiết bị di động ở hướng ngang, nút mở rộng chỉ được hiển thị khi thanh bên được thu gọn.',
                            style: TextStyle(fontSize: 12),
                          ),
                          for (final (group, label, description) in const [
                            (
                              CardCoverGroup.home,
                              'Tỷ lệ bìa thẻ nhà',
                              'Được sử dụng cho thẻ video và thẻ phát sóng trực tiếp trong các tab phụ trên trang chủ, chương trình phát sóng trực tiếp và kết quả tìm kiếm.',
                            ),
                            (
                              CardCoverGroup.videoDynamic,
                              'Tỷ lệ bìa thẻ động',
                              'Lưới card video cho Video Dynamics.',
                            ),
                            (
                              CardCoverGroup.mine,
                              'Tỷ lệ bìa thẻ của tôi',
                              'Được sử dụng để xem sau, các mục yêu thích, lịch sử và video của tôi trong không gian cá nhân và các mục yêu thích trên không gian chính UP.',
                            ),
                          ]) ...[
                            _choices(
                              label,
                              s.responsiveLayout.cardCoverRatioFor(group),
                              const {
                                CardCoverRatio.widescreen: '16:9',
                                CardCoverRatio.standard: '4:3',
                              },
                              (ratio) =>
                                  controller.setCardCoverRatio(group, ratio),
                            ),
                            Text(
                              description,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                          ResponsiveLayoutSettingsControls(
                            settings: s.responsiveLayout,
                            onVideoGridChanged:
                                controller.setVideoGridMinWidths,
                            onNavigationChanged:
                                controller.setNavigationBreakpoints,
                            onPlaybackChanged:
                                controller.setPlaybackSideBySideWidth,
                          ),
                          _slider(
                            'Chiều rộng của cột bên phải của trang phát',
                            s.responsiveLayout.playbackSidebarWidth,
                            ResponsiveLayoutSettings.minPlaybackSidebarWidth,
                            ResponsiveLayoutSettings.maxPlaybackSidebarWidth,
                            controller.setPlaybackSidebarWidth,
                            ' Pixel logic',
                            false,
                            true,
                            (ResponsiveLayoutSettings.maxPlaybackSidebarWidth -
                                    ResponsiveLayoutSettings
                                        .minPlaybackSidebarWidth) ~/
                                10,
                          ),
                          const Text(
                            'Bố cục bên trái và bên phải của video, phim, chương trình phát sóng trực tiếp và khóa học được chia sẻ và mặc định là 380. Cửa sổ hẹp dành không gian cho trình phát.',
                            style: TextStyle(fontSize: 12),
                          ),
                          for (final (page, label) in const [
                            (PlaybackSplitPage.video, 'Kiểu bố cục trang video bên trái và bên phải'),
                            (PlaybackSplitPage.pgc, 'Phong cách bố cục bên trái và bên phải của trang kịch'),
                            (PlaybackSplitPage.course, 'Kiểu bố cục trang khóa học bên trái và bên phải'),
                            (PlaybackSplitPage.live, 'Trang trực tiếp kiểu bố cục trái và phải'),
                          ])
                            _choices(
                              label,
                              s.responsiveLayout.playbackSplitStyleFor(page),
                              const {
                                PlaybackSplitStyle.automatic: 'Tự động',
                                PlaybackSplitStyle.right: 'Thông tin bên phải',
                                PlaybackSplitStyle.below: 'Thông tin bên dưới',
                              },
                              (style) =>
                                  controller.setPlaybackSplitStyle(page, style),
                            ),
                          const Text(
                            'Sau khi vào bố cục trái phải, chế độ tự động sẽ đặt thông tin ở cuối màn hình khi có đủ khoảng trắng ở trên và dưới màn hình.',
                            style: TextStyle(fontSize: 12),
                          ),
                          _choices('Nhãn mặc định của trang động', s.defaultDynamicTab, const {
                            DynamicPageTab.dynamic: 'Bảng tin',
                            DynamicPageTab.videoDynamic: 'Cập nhật video',
                          }, controller.setDefaultDynamicTab),
                          const Text(
                            'Mở tab đã chọn khi vào trang động lần đầu tiên và tiếp tục chuyển đổi thủ công trong quá trình chạy này; sau khi sửa đổi cài đặt này, nó sẽ có hiệu lực vào lần tiếp theo bạn vào trang động.',
                            style: TextStyle(fontSize: 12),
                          ),
                          _choices('Áp dụng chủ đề', s.theme, const {
                            AppThemePreference.system: 'Theo dõi hệ thống',
                            AppThemePreference.light: 'Màu sáng',
                            AppThemePreference.dark: 'Tối',
                          }, controller.setTheme),
                          _choices('Chia tỷ lệ giao diện', s.interfaceScale, {
                            for (final scale in InterfaceScalePreference.values)
                              scale: scale.percent == null
                                  ? 'Tự động'
                                  : '${scale.percent}%',
                          }, controller.setInterfaceScale),
                          const Text(
                            'Tự động theo dõi tỷ lệ máy tính để bàn hoặc hệ thống. Độ phóng đại thủ công dựa trên kích thước giao diện ban đầu của nền tảng.',
                            style: TextStyle(fontSize: 12),
                          ),
                          _choices('Phông chữ giao diện', s.font, const {
                            AppFontPreference.douyinSans: 'Font Douyin',
                            AppFontPreference.harmonyOsSans: 'HarmonyOS Sans',
                            AppFontPreference.system: 'Mặc định hệ thống',
                          }, controller.setFont),
                          SystemFontPicker(
                            family: s.font == AppFontPreference.installed
                                ? s.systemFontFamily
                                : null,
                            onSelected: (family) =>
                                _save(() => controller.setSystemFont(family)),
                          ),
                          Text(
                            'Xem trước phông chữ: Bilibili BiliSail (Bifan) · Aa 0123456789',
                            style: TextStyle(fontFamily: s.fontFamily),
                          ),
                          const SizedBox(height: 20),
                          _choices('Cuộn hoạt hình', s.wheelScrollAnimation, const {
                            WheelScrollAnimation.spring: 'Mùa xuân ban đầu',
                            WheelScrollAnimation.chromium: 'Crom mịn',
                            WheelScrollAnimation.multiplatform: 'Làm mịn đa nền tảng',
                          }, controller.setWheelScrollAnimation),
                          const Text(
                            'Dùng cho bánh xe chuột của máy tính để bàn, giữ nguyên vị trí cuộn hiện tại khi chuyển đổi.',
                            style: TextStyle(fontSize: 12),
                          ),
                          if (s.wheelScrollAnimation ==
                              WheelScrollAnimation.chromium)
                            _choices(
                              'Các loại hoạt ảnh crom',
                              s.chromiumScrollCurve,
                              const {
                                ChromiumScrollCurve.easeInOut: 'EaseInOut',
                                ChromiumScrollCurve.impulse: 'Impulse',
                              },
                              controller.setChromiumScrollCurve,
                            ),
                          if (s.wheelScrollAnimation ==
                              WheelScrollAnimation.multiplatform)
                            const Text(
                              'Smooth_scroll_multiplatform: Thời lượng cơ bản là 380 mili giây và khoảng cách là 2 lần; độ phóng đại bên dưới được điều chỉnh trên cơ sở này.',
                              style: TextStyle(fontSize: 12),
                            ),
                          _slider(
                            'Hệ số khoảng cách lăn',
                            s.wheelScrollDistanceMultiplier,
                            .25,
                            4,
                            controller.setWheelScrollDistanceMultiplier,
                            '×',
                            false,
                            true,
                            75,
                          ),
                          if (s.wheelScrollAnimation !=
                              WheelScrollAnimation.spring) ...[
                            _slider(
                              'Hệ số thời lượng hoạt ảnh',
                              s.wheelScrollDurationMultiplier,
                              .25,
                              3,
                              controller.setWheelScrollDurationMultiplier,
                              '×',
                            ),
                            const Text(
                              'Độ phóng đại mặc định là 1,30; 1,00 là thời lượng hoạt ảnh gốc. Con số càng cao thì quá trình chuyển đổi càng mượt mà. Chỉ ảnh hưởng đến bánh xe chuột.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                          TextButton(
                            key: const ValueKey(
                              'reset-wheel-scroll-parameters',
                            ),
                            onPressed:
                                s.chromiumScrollCurve ==
                                        ChromiumScrollCurve.easeInOut &&
                                    s.wheelScrollDistanceMultiplier == 1 &&
                                    s.wheelScrollDurationMultiplier ==
                                        defaultWheelScrollDurationMultiplier
                                ? null
                                : () => _save(
                                    controller.resetWheelScrollParameters,
                                  ),
                            child: const Text('Khôi phục các tham số cuộn mặc định'),
                          ),
                          if (s.wheelScrollAnimation ==
                              WheelScrollAnimation.spring) ...[
                            _slider(
                              'Tỷ lệ giảm chấn con lăn',
                              s.wheelDampingRatio,
                              .5,
                              2,
                              controller.setWheelDampingRatio,
                            ),
                            const Text(
                              'Được sử dụng cho hoạt ảnh mùa xuân nguyên bản, có hiệu lực sau khi nhả thanh trượt, mặc định là 1,30. Nhỏ hơn 1 có độ nảy cao hơn và lớn hơn 1 có độ bóng mềm hơn.',
                              style: TextStyle(fontSize: 12),
                            ),
                            TextButton(
                              key: const ValueKey('reset-wheel-damping-ratio'),
                              onPressed: s.wheelDampingRatio == 1.3
                                  ? null
                                  : () => _save(
                                      () =>
                                          controller.setWheelDampingRatio(1.3),
                                    ),
                              child: const Text('Khôi phục tỷ lệ giảm chấn mặc định'),
                            ),
                          ],
                        ]),
                      if (widget.category == SettingsCategory.shortcuts)
                        _section('Phím tắt', [
                          ShortcutSettingsSection(
                            settings: s.shortcuts,
                            save: (value) => controller.setShortcuts(value),
                          ),
                        ]),
                      if (widget.category == SettingsCategory.recommendation)
                        _section('Cài đặt phát trực tuyến được đề xuất', [
                          RecommendationSettingsSection(
                            settings: s.recommendations,
                            defaultSettings: ref
                                .watch(settingsDefaultsProvider)
                                .recommendations,
                            save: (change) => controller.update(
                              (current) => current.copyWith(
                                recommendations: change(
                                  current.recommendations,
                                ),
                              ),
                            ),
                          ),
                        ]),
                      if (widget.category == SettingsCategory.cache)
                        _section('Bộ nhớ đệm', [
                          _toggle(
                            'Bộ nhớ đệm hình ảnh',
                            s.cacheImages,
                            controller.setCacheImages,
                            'Chia sẻ ảnh bìa và bộ đệm hình đại diện để giảm tải lặp lại khi chuyển trang. Sau khi đóng, dừng đọc và ghi bộ đệm hình ảnh và hình ảnh hiện đang hiển thị sẽ được giữ lại.',
                          ),
                        ]),
                      if (widget.category == SettingsCategory.playback)
                        _section('Phát', [
                          _toggle(
                            'Thu nhỏ video bằng hai ngón tay',
                            s.playerShrinkVideo,
                            (v) => controller.update(
                              (c) => c.copyWith(playerShrinkVideo: v),
                            ),
                            'Chụm để phóng to và di chuyển màn hình, cho phép thu nhỏ tới 0,75x và phóng to lên tới 2x',
                          ),
                          _toggle(
                            'Vuốt ở giữa để chuyển sang toàn màn hình',
                            s.playerFullscreenGesture,
                            (v) => controller.update(
                              (c) => c.copyWith(playerFullscreenGesture: v),
                            ),
                            'Chạm vào 1/3 giữa video, trượt lên để vào toàn màn hình, trượt xuống để thoát',
                          ),
                          _toggle(
                            'Đảo ngược cử chỉ toàn màn hình',
                            s.playerFullscreenGestureReverse,
                            (v) => controller.update(
                              (c) =>
                                  c.copyWith(playerFullscreenGestureReverse: v),
                            ),
                            'Sau khi mở xong trượt xuống giữa để vào full màn hình, trượt lên để thoát.',
                          ),
                          _toggle(
                            'Trượt để điều chỉnh độ sáng và âm lượng',
                            s.fullscreenSwipeControls,
                            controller.setFullscreenSwipeControls,
                            'Cả màn hình bình thường và toàn màn hình đều có sẵn. Chạm vào phần ba bên trái để điều chỉnh độ sáng và phần ba bên phải để điều chỉnh âm lượng.',
                          ),
                          PlayerControlsModeSetting(
                            value: s.playerControlsMode,
                            onChanged: (mode) => unawaited(
                              _save(
                                () => controller.setPlayerControlsMode(mode),
                              ),
                            ),
                          ),
                          _SettingSlider(
                            title: 'Nổi bật/Cuộn lên xuống độ mờ nền',
                            value: s.featuredOverlayBackgroundOpacity,
                            min: 0,
                            max: 100,
                            suffix: '%',
                            fractionDigits: 0,
                            save: (value) => _save(
                              () => controller
                                  .setFeaturedOverlayBackgroundOpacity(value),
                            ),
                          ),
                          _toggle(
                            'Hiển thị thanh tiến trình dưới cùng khi ẩn điều khiển',
                            s.showCollapsedProgress,
                            controller.setShowCollapsedProgress,
                            'Khi phát video và phim, thanh tiến trình chi tiết sẽ hiển thị ở cuối màn hình.',
                          ),
                          _toggle(
                            'Khu vực bình luận được hiển thị theo mặc định khi vào trang phát.',
                            s.defaultShowComments,
                            controller.setDefaultShowComments,
                            'Khi mở video, phim hay khóa học thì khu vực bình luận sẽ hiển thị đầu tiên, khi đóng lại thì mặc định sẽ hiển thị phần giới thiệu.',
                          ),
                          _toggle(
                            'Tự động đóng thanh bên của trang phát',
                            s.autoCollapsePlaybackSidebar,
                            controller.setAutoCollapsePlaybackSidebar,
                            'Khi vào trang phát, thông tin ở bên phải hoặc cuối màn hình được thu gọn theo mặc định và có thể mở rộng theo cách thủ công.',
                          ),
                          _toggle(
                            'Tự động phát',
                            s.autoPlay,
                            controller.setAutoPlay,
                            'Bắt đầu phát sau khi mở nội dung theo yêu cầu; nó sẽ tự động bắt đầu khi vào phòng phát sóng trực tiếp mới',
                          ),
                          _toggle(
                            'Tự động bỏ qua phần ghi công mở đầu/kết thúc chính thức',
                            s.autoSkipPgcIntroOutro,
                            controller.setAutoSkipPgcIntroOutro,
                            'Áp dụng cho các bộ phim truyền hình dành cho người hâm mộ, các tác phẩm sáng tạo và phim truyền hình quốc gia, sử dụng phạm vi do Bilibili cung cấp. Khi trợ lý trên không tự động bỏ qua phần đầu/cuối của phim, nó cũng sẽ ưu tiên cho phạm vi chính thức và sử dụng dữ liệu trên không nếu thiếu.',
                          ),
                          _toggle(
                            'Phát ở chế độ nền',
                            s.backgroundPlayback,
                            controller.setBackgroundPlayback,
                            'Cho phép thiết bị đầu cuối di động tiếp tục phát ở chế độ nền; chuyển sang nền để tự động tạm dừng sau khi đóng và cần tiếp tục thủ công sau khi quay lại nền trước',
                          ),
                          _toggle(
                            'Phát bài di chuột',
                            s.videoCardHoverPlayback,
                            controller.setVideoCardHoverPlayback,
                            'Bản xem trước sẽ được phát âm thầm khi chuột ở trên card màn hình hoặc card phát sóng trực tiếp. Tắt nó có thể làm giảm việc sử dụng tài nguyên và lưu lượng.',
                          ),
                          if (defaultTargetPlatform ==
                              TargetPlatform.android) ...[
                            _choices(
                              'Đầu ra âm thanh',
                              s.androidAudioOutput.driver,
                              {
                                for (final driver in AndroidAudioDriver.values)
                                  driver: driver.label,
                              },
                              (driver) => controller.update(
                                (c) => c.copyWith(
                                  androidAudioOutput: (
                                    driver: driver,
                                    mode: c.androidAudioOutput.mode,
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              s.androidAudioOutput.driverHint,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            _choices(
                              'Chế độ hiệu suất OpenSL ES',
                              s.androidAudioOutput.mode,
                              {
                                for (final mode in OpenSlPerformanceMode.values)
                                  mode: mode.label,
                              },
                              (mode) => controller.update(
                                (c) => c.copyWith(
                                  androidAudioOutput: (
                                    driver: c.androidAudioOutput.driver,
                                    mode: mode,
                                  ),
                                ),
                              ),
                              enabled: s.androidAudioOutput.driver.mayUseOpenSl,
                            ),
                            Text(
                              s.androidAudioOutput.modeHint,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                          PlaybackCacheSettingsTile(
                            value: s.playbackCache,
                            save: (value) => _save(
                              () => controller.update(
                                (current) =>
                                    current.copyWith(playbackCache: value),
                              ),
                            ),
                          ),
                          _toggle(
                            'Thanh tiến trình năng lượng cao',
                            s.highEnergyProgressEnabled,
                            controller.setHighEnergyProgressEnabled,
                            'Hiển thị đường cong nhiệt video; nếu có chương thì chương sẽ được hiển thị đầu tiên',
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Chế độ phát'),
                            subtitle: const Text(
                              'Danh sách lặp lại thứ tự ban đầu của các tập, hàng đợi phát, bộ sưu tập hoặc nhóm phim hiện tại. Trang nổi bật luôn quay vòng qua một tập duy nhất.',
                            ),
                            trailing: DropdownButton<PlaybackMode>(
                              value: s.playbackMode,
                              items: [
                                for (final mode in PlaybackMode.values)
                                  DropdownMenuItem(
                                    value: mode,
                                    child: Text(mode.label),
                                  ),
                              ],
                              onChanged: (mode) {
                                if (mode != null) {
                                  unawaited(
                                    _save(
                                      () => controller.setPlaybackMode(mode),
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                          _toggle(
                            'Phát liên tục các video liên quan',
                            s.continuousRelatedPlayback,
                            controller.setContinuousRelatedPlayback,
                            'Ở chế độ phát lại liên tục, các video liên quan sẽ tiếp tục phát sau khi phát P/bộ sưu tập; hàng đợi phát lại và phim sẽ vẫn dừng ở cuối.',
                          ),
                          _toggle(
                            'Cho phép nhiều tab phát cùng lúc',
                            s.allowConcurrentPlayback,
                            s.navigationMode ==
                                    WorkspaceNavigationMode.multipleTabs
                                ? controller.setAllowConcurrentPlayback
                                : null,
                            'Chỉ có hiệu lực ở chế độ nhiều tab; chuyển đổi các tab đang phát sau khi đóng sẽ tạm dừng các tab khác',
                          ),
                          _toggle(
                            'Ghi nhớ tiến trình phát lại',
                            s.resumePlayback,
                            controller.setResumePlayback,
                            'Ưu tiên tiếp tục xem từ bản ghi cục bộ và sử dụng tiến trình đám mây khi không có bản ghi cục bộ.',
                          ),
                          _choices(
                            'Độ phân giải mặc định của video',
                            s.preferredQuality,
                            videoQualityOptions,
                            controller.setPreferredQuality,
                          ),
                          const Text(
                            'Các lựa chọn định nghĩa có sẵn được trả về bởi giao diện; quyền và hạn chế nguồn vẫn được áp dụng',
                            style: TextStyle(fontSize: 12),
                          ),
                          _choices(
                            'Định nghĩa mặc định phát sóng trực tiếp',
                            s.preferredLiveQuality,
                            AppSettings.liveQualityOptions,
                            controller.setPreferredLiveQuality,
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Tùy chọn phát trực tiếp'),
                            subtitle: Text(
                              '${s.liveStreamPreference.label}; Bạn có thể chọn và ghi nhớ tổ hợp trên trang phát sóng trực tiếp',
                            ),
                            trailing: s.liveStreamPreference.isAutomatic
                                ? null
                                : TextButton(
                                    onPressed: () => _save(
                                      () => controller.setLiveStreamPreference(
                                        LiveStreamPreference.automatic,
                                      ),
                                    ),
                                    child: const Text('Khôi phục tự động'),
                                  ),
                          ),
                          const Text(
                            'Dùng cho các phòng phát sóng trực tiếp mới mở; độ phân giải được máy chủ tự động chọn và các quyền cũng như hạn chế về nguồn trực tiếp vẫn được áp dụng. Việc lựa chọn thủ công phòng phát sóng trực tiếp hiện tại vẫn không thay đổi.',
                            style: TextStyle(fontSize: 12),
                          ),
                          PlaybackRateOptionsSetting(
                            rates: s.playbackRates,
                            onChanged: controller.setPlaybackRates,
                          ),
                          _choices('Tốc độ phát lại mặc định', s.defaultPlaybackRate, {
                            for (final rate in s.playbackRates)
                              rate: '${rate}x',
                          }, controller.setDefaultPlaybackRate),
                          const Text(
                            'Sử dụng tốc độ mặc định khi khởi động; sau khi tắt bộ nhớ tốc độ, mỗi video, tập, tập mới sẽ sử dụng tốc độ này',
                            style: TextStyle(fontSize: 12),
                          ),
                          _toggle(
                            'Tốc độ phát lại bộ nhớ',
                            s.rememberPlaybackRate,
                            controller.setRememberPlaybackRate,
                            'Sau khi bật tính năng này, các video tiếp theo trong lần chạy này sẽ kế thừa hệ số nhân được chọn thủ công gần đây nhất; khởi động lại ứng dụng và sử dụng hệ số nhân mặc định.',
                          ),
                          _toggle(
                            'Bộ nhớ âm lượng toàn cầu',
                            s.rememberVolumeGlobally,
                            controller.setRememberVolumeGlobally,
                            'Bỏ qua âm lượng mặc định sau khi bật, ghi nhớ âm lượng đã sử dụng gần đây và tiếp tục sử dụng sau khi khởi động lại ứng dụng',
                          ),
                          _slider(
                            'Âm lượng mặc định',
                            s.defaultVolume,
                            0,
                            100,
                            controller.setDefaultVolume,
                            '%',
                            true,
                            !s.rememberVolumeGlobally,
                          ),
                          Text(
                            s.rememberVolumeGlobally
                                ? 'Bộ nhớ âm lượng chung đã được bật và âm lượng mặc định sẽ không có hiệu lực trong thời điểm hiện tại; sau khi tắt, âm lượng mặc định sẽ được sử dụng vào lần khởi chạy ứng dụng tiếp theo.'
                                : 'Âm lượng mặc định được sử dụng khi khởi động; sau khi trang phát lại được sửa đổi, lần phát lại tiếp theo trong lần chạy này sẽ kế thừa âm lượng đã sửa đổi.',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ]),
                      if (widget.category == SettingsCategory.playback)
                        _section('Dòng CDN', [
                          CdnSettingsTile(preference: s.mediaCdn),
                          const Text(
                            'Lập kế hoạch giao diện được kế thừa tự động; nhà điều hành thích sử dụng dòng trả về trước và cũng có thể chọn các nút CDN cụ thể. Hãy thử địa chỉ thay thế ban đầu khi kết nối không thành công.',
                            style: TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 8),
                          const Text('Áp dụng cho video, phim, khóa học và bản xem trước di chuột, nó sẽ có hiệu lực vào lần tải nguồn phát lại tiếp theo.'),
                        ]),
                      if (widget.category == SettingsCategory.playback)
                        _section('Bộ giải mã video', [
                          _choices('Phương pháp giải mã video', s.videoDecoding, const {
                            VideoDecodingPreference.software: 'Giải mã phần mềm',
                            VideoDecodingPreference.automatic: 'Giải mã phần cứng (ưu tiên)',
                          }, controller.setVideoDecoding),
                          Text(
                            s.videoDecoding == VideoDecodingPreference.automatic
                                ? 'Ưu tiên sử dụng giải mã phần cứng và quay lại giải mã phần mềm khi mã hóa hiện tại không được hỗ trợ.'
                                : 'Việc sử dụng media_kit để giải mã phần mềm có thể làm tăng mức sử dụng CPU và mức tiêu thụ điện năng.',
                            style: const TextStyle(fontSize: 12),
                          ),
                          if (defaultTargetPlatform ==
                              TargetPlatform.android) ...[
                            _choices(
                              'Đầu ra video Android',
                              s.androidVideoOutput,
                              const {
                                AndroidVideoOutputPreference.renderedTexture:
                                    'Kết xuất tương thích (mặc định)',
                                AndroidVideoOutputPreference.directTexture:
                                    'Giải mã thẳng ra khỏi kết cấu (thử nghiệm)',
                              },
                              controller.setAndroidVideoOutput,
                              enabled:
                                  s.videoDecoding ==
                                  VideoDecodingPreference.automatic,
                            ),
                            Text(
                              s.videoDecoding ==
                                      VideoDecodingPreference.software
                                  ? 'Giải mã phần mềm sử dụng kết xuất tương thích; chuyển về giải mã phần cứng sẽ khôi phục các tùy chọn đầu ra đã lưu.'
                                  : 'Giữ rào cản, phụ đề và điều khiển. Giải mã trực tiếp yêu cầu hỗ trợ phần cứng thiết bị; HDR/Dolby Vision tự động sử dụng kết xuất tương thích và có thể chuyển trở lại khi các hình ảnh khác không bình thường.',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                          const Text(
                            'Cài đặt giải mã áp dụng cho video, phim, chương trình phát sóng trực tiếp, khóa học, phát lại ngoại tuyến và xem trước khi di chuột và sẽ có hiệu lực vào lần tiếp theo bạn mở hoặc tải lại nguồn phát lại.',
                            style: TextStyle(fontSize: 12),
                          ),
                          _choices('Ưu tiên mã hóa video', s.preferredVideoCodec, const {
                            VideoCodecPreference.h264: 'H.264/AVC (mặc định)',
                            VideoCodecPreference.hevc: 'H.265 / HEVC',
                            VideoCodecPreference.av1: 'AV1',
                            VideoCodecPreference.dolbyVision: 'Tầm nhìn Dolby / dvh1',
                          }, controller.setPreferredVideoCodec),
                          const Text(
                            'Đối với video và phim: Trước tiên hãy chọn độ phân giải có sẵn, sau đó chọn mã hóa. Chương trình phát sóng trực tiếp có thể chọn giao thức, định dạng và mã hóa độc lập trên trang phát lại; hiệu ứng hiển thị Dolby thực tế phụ thuộc vào thiết bị và đầu ra.',
                            style: TextStyle(fontSize: 12),
                          ),
                          _choices('Ưu tiên chất lượng âm thanh', s.preferredAudioQuality, {
                            for (final quality in AudioQualityPreference.values)
                              quality: quality.label,
                          }, controller.setPreferredAudioQuality),
                          const Text(
                            'Thích hợp cho video và phim; ưu tiên chất lượng âm thanh đã chọn, nếu thiếu sẽ quay về AAC bình thường. Nó sẽ có hiệu lực vào lần tiếp theo nguồn phát lại được tải.',
                          ),
                        ]),
                      if (widget.category == SettingsCategory.danmaku)
                        _section('Danmaku', [
                          DanmakuSettingsControls(
                            settings: s,
                            save: (change) async {
                              await controller.update(change);
                            },
                          ),
                        ]),
                      if (widget.category == SettingsCategory.subtitles)
                        _section('Phụ đề', [
                          _toggle(
                            'Hiển thị phụ đề theo mặc định',
                            s.subtitlesEnabled,
                            controller.setSubtitlesEnabled,
                            'Tự động chọn phụ đề khi có sẵn',
                          ),
                          _slider(
                            'Kích thước phông chữ phụ đề',
                            s.subtitleFontScale,
                            .5,
                            2,
                            controller.setSubtitleFontScale,
                            '×',
                          ),
                          _slider(
                            'Độ mờ nền của phụ đề',
                            s.subtitleBackgroundOpacity,
                            0,
                            1,
                            controller.setSubtitleBackgroundOpacity,
                          ),
                          _slider(
                            'Khoảng cách dưới cùng của phụ đề',
                            s.subtitleBottomPadding,
                            0,
                            240,
                            controller.setSubtitleBottomPadding,
                            ' px',
                          ),
                        ]),
                      if (widget.category == SettingsCategory.sponsorBlock)
                        _section('Trợ lý tua nhanh', [
                          const Text(
                            'Sau khi bật nó, hãy truy vấn bsbsb.top của bên thứ ba để tìm video clip hiện tại mà không chuyển số tài khoản. Theo mặc định, tất cả các danh mục đều được nhắc và chọn theo cách thủ công nhưng cũng có thể bị tắt hoặc thay đổi để tự động bỏ qua.',
                          ),
                          _choices('Chế độ làm việc', s.sponsorBlockMode, const {
                            SponsorBlockMode.disabled: 'Đóng',
                            SponsorBlockMode.manual: 'Lời nhắc thủ công',
                            SponsorBlockMode.automatic: 'Tự động bỏ qua',
                          }, controller.setSponsorBlockMode),
                          _slider(
                            'Khoảng cách dưới cùng của nút bỏ qua',
                            s.sponsorBlockBottomPadding,
                            0,
                            240,
                            controller.setSponsorBlockBottomPadding,
                            ' px',
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final entry in const {
                                'sponsor': 'Quảng cáo tài trợ',
                                'intro': 'Đoạn mở đầu',
                                'outro': 'Đoạn kết thúc',
                                'selfpromo': 'Tự quảng bá',
                                'interaction': 'Nhắc tương tác',
                                'preview': 'Trailer',
                              }.entries)
                                FilterChip(
                                  label: Text(entry.value),
                                  selected: s.sponsorBlockCategories.contains(
                                    entry.key,
                                  ),
                                  onSelected: (selected) => _save(
                                    () => controller.setSponsorBlockCategories(
                                      selected
                                          ? [
                                              ...s.sponsorBlockCategories,
                                              entry.key,
                                            ]
                                          : s.sponsorBlockCategories
                                                .where((v) => v != entry.key)
                                                .toList(),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ]),
                      if (widget.category == SettingsCategory.about)
                        _section('Giới thiệu', [
                          _toggle(
                            'Kiểm tra các bản cập nhật trước khi phát hành',
                            s.checkPrereleaseUpdates,
                            controller.setCheckPrereleaseUpdates,
                            'Khi được bật, cả kiểm tra cập nhật thủ công và tự động sẽ bao gồm các phiên bản tiền phát hành.',
                          ),
                          const _AboutSettingsContent(),
                          const SizedBox(height: 12),
                          ..._usageNotice,
                        ]),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

final class _AboutSettingsContent extends ConsumerWidget {
  const _AboutSettingsContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(installedAppVersionProvider);
    final update = ref.watch(appUpdateControllerProvider);
    final controller = ref.read(appUpdateControllerProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Ứng dụng khách bên thứ ba đa nền tảng của Bilibili tập trung vào trải nghiệm xem'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('BiliSail'),
          subtitle: Text(
            version.value?.label ?? (version.hasError ? 'Thông tin phiên bản chưa có sẵn' : 'Phiên bản đọc...'),
          ),
          onTap: () => showAboutDialog(
            context: context,
            applicationName: 'BiliSail',
            applicationVersion: version.value?.label ?? '',
            children: const [
              Text('Ứng dụng khách bên thứ ba đa nền tảng của Bilibili tập trung vào trải nghiệm xem'),
              SizedBox(height: 12),
              ..._usageNotice,
            ],
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('GitHub'),
          subtitle: Text(AppUpdateLinks.repository.toString()),
          trailing: const Icon(Icons.open_in_new),
          onTap: () async {
            final opened = await controller.openRepository();
            if (!opened && context.mounted) {
              showAppNotice(context, 'Không mở được trình duyệt, vui lòng sao chép địa chỉ GitHub để truy cập');
            }
          },
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: update.checking
              ? null
              : () => unawaited(controller.checkManually()),
          icon: update.checking
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.system_update_alt),
          label: Text(update.checking ? 'Đang kiểm tra cập nhật…' : 'Kiểm tra các bản cập nhật'),
        ),
        const SizedBox(height: 8),
        const Text('Nó sẽ tự động kiểm tra các bản cập nhật khi bạn mở ứng dụng lần đầu tiên mỗi ngày và sẽ chỉ tự động nhắc nhở bạn một lần cho mỗi phiên bản mới (bao gồm cả số bản dựng).'),
        if (update.message case final message?) ...[
          const SizedBox(height: 8),
          Text(message),
        ],
      ],
    );
  }
}

final class _SettingSlider extends StatefulWidget {
  const _SettingSlider({
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.suffix,
    required this.save,
    this.continuous = false,
    this.enabled = true,
    this.divisions,
    this.fractionDigits,
  });
  final String title, suffix;
  final double value, min, max;
  final Future<void> Function(double) save;
  final bool continuous;
  final bool enabled;
  final int? divisions;
  final int? fractionDigits;
  @override
  State<_SettingSlider> createState() => _SettingSliderState();
}

final class _SettingSliderState extends State<_SettingSlider> {
  double? _draft;
  @override
  Widget build(BuildContext context) {
    final value = (_draft ?? widget.value).clamp(widget.min, widget.max);
    final fractionDigits = widget.fractionDigits ?? (value < 4 ? 2 : 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${widget.title} · ${value.toStringAsFixed(fractionDigits)}${widget.suffix}',
        ),
        Slider(
          value: value,
          min: widget.min,
          max: widget.max,
          divisions: widget.continuous
              ? null
              : widget.divisions ??
                    ((widget.max - widget.min) * (widget.max <= 3 ? 20 : 1))
                        .round(),
          onChanged: widget.enabled ? (v) => setState(() => _draft = v) : null,
          onChangeEnd: widget.enabled
              ? (v) async {
                  await widget.save(v);
                  if (mounted) setState(() => _draft = null);
                }
              : null,
        ),
      ],
    );
  }
}
