enum MediaCdnPreference {
  automatic('Tự động (mặc định)'),
  regular('Ưu tiên CDN thông thường'),
  tencent('Ưu tiên đám mây Tencent'),
  huawei('Ưu tiên Huawei Cloud'),
  alibaba('Ưu tiên đám mây của Alibaba'),
  baidu('Ưu tiên đám mây Baidu'),
  ali('Ali (Đám mây Alibaba)', 'upos-sz-mirrorali.bilivideo.com'),
  alib('Alib (Đám mây Alibaba)', 'upos-sz-mirroralib.bilivideo.com'),
  alio1('Alio1 (Đám mây Alibaba)', 'upos-sz-mirroralio1.bilivideo.com'),
  cos('Cos (Tencent Cloud)', 'upos-sz-mirrorcos.bilivideo.com'),
  cosb('Cosb (Tencent Cloud VOD)', 'upos-sz-mirrorcosb.bilivideo.com'),
  coso1('Coso1 (Tencent Cloud)', 'upos-sz-mirrorcoso1.bilivideo.com'),
  hw('Hw (Huawei Cloud)', 'upos-sz-mirrorhw.bilivideo.com'),
  hwb('Hwb (Huawei Cloud)', 'upos-sz-mirrorhwb.bilivideo.com'),
  hwo1('Hwo1 (Đám mây Huawei)', 'upos-sz-mirrorhwo1.bilivideo.com'),
  hw08c('08c (Huawei Đám mây)', 'upos-sz-mirror08c.bilivideo.com'),
  hw08h('08h (Huawei Cloud)', 'upos-sz-mirror08h.bilivideo.com'),
  hw08ct('08ct (Huawei Cloud)', 'upos-sz-mirror08ct.bilivideo.com'),
  tfHw('Tf_hw (Đám mây Huawei)', 'upos-tf-all-hw.bilivideo.com'),
  tfTx('Tf_tx (Tencent Cloud)', 'upos-tf-all-tx.bilivideo.com'),
  akamai('Akamai (ở nước ngoài)', 'upos-hz-mirrorakam.akamaized.net'),
  aliov('Aliov (Alibaba Cloud ở nước ngoài)', 'upos-sz-mirroraliov.bilivideo.com'),
  cosov('Cosov (Tencent Cloud ở nước ngoài)', 'upos-sz-mirrorcosov.bilivideo.com'),
  hwov('Hwov (Huawei Cloud ở nước ngoài)', 'upos-sz-mirrorhwov.bilivideo.com'),
  hkBcache('Hk_bcache (Bilibili ở nước ngoài)', 'cn-hk-eq-bcache-01.bilivideo.com');

  const MediaCdnPreference(this.label, [this.host]);
  final String label;
  final String? host;
}

List<Uri> orderMediaCdnUrls(Iterable<Uri> urls, MediaCdnPreference preference) {
  final provided = _orderProvidedUrls(urls, preference);
  final host = preference.host;
  if (host == null) return provided;
  final existing = provided.where((url) => url.host == host).firstOrNull;
  // Only the shared UPOS object path can be used on a different mirror.
  // PCDN resource paths, arbitrary hosts, credentials and custom ports stay intact.
  final source = provided.where(_canUseMirror).firstOrNull;
  final target = existing ?? source?.replace(host: host);
  return List.unmodifiable({?target, ...provided});
}

Uri? mediaCdnProbeUrl(Iterable<Uri> urls, MediaCdnPreference preference) {
  final ordered = orderMediaCdnUrls(urls, preference);
  final host = preference.host;
  return host == null
      ? ordered.firstOrNull
      : ordered.where((url) => url.host == host).firstOrNull;
}

bool _canUseMirror(Uri uri) =>
    (uri.scheme == 'https' || uri.scheme == 'http') &&
    uri.userInfo.isEmpty &&
    !uri.hasPort &&
    uri.path.startsWith('/upgcxcode/') &&
    ((uri.host.startsWith('upos-') && uri.host.endsWith('.bilivideo.com')) ||
        uri.host == MediaCdnPreference.akamai.host);

List<Uri> _orderProvidedUrls(
  Iterable<Uri> urls,
  MediaCdnPreference preference,
) {
  final unique = urls.toSet().toList();
  bool preferred(Uri uri) {
    final host = uri.host.toLowerCase();
    if (preference.host case final target?) return host == target;
    // The API's first URL can be a PCDN that serves the header promptly but
    // stalls on the Range needed for resume. Use returned regular CDNs from
    // the first open, keeping provider order and every original fallback.
    if (preference == MediaCdnPreference.automatic ||
        preference == MediaCdnPreference.regular) {
      final regularHost =
          (host.startsWith('upos-') || host.startsWith('proxy-tf-')) &&
          (host.endsWith('.bilivideo.com') || host.endsWith('.akamaized.net'));
      final node = host.split('-').elementAtOrNull(2);
      // Some PCDN addresses also use an UPOS hostname. Their query/node marks
      // must not rank them ahead of an ordinary returned mirror.
      return regularHost &&
          node?.startsWith('302') != true &&
          uri.queryParameters['os'] != 'mcdn';
    }
    if (!host.endsWith('.bilivideo.com')) return false;
    return switch (preference) {
      MediaCdnPreference.automatic || MediaCdnPreference.regular => false,
      MediaCdnPreference.tencent =>
        host.startsWith('upos-') &&
            RegExp(r'(?:mirror|estg)cos').hasMatch(host),
      MediaCdnPreference.huawei =>
        host.startsWith('upos-') && host.contains('mirrorhw'),
      MediaCdnPreference.alibaba =>
        host.startsWith('upos-') && host.contains('mirrorali'),
      MediaCdnPreference.baidu =>
        host.startsWith('upos-') && host.contains('mirrorbd'),
      _ => false,
    };
  }

  return List.unmodifiable([
    ...unique.where(preferred),
    ...unique.where((url) => !preferred(url)),
  ]);
}
