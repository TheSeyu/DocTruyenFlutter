import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../services/offline_service.dart';
import '../services/services.dart';

final _bundled = RegExp(
  r'^(/demo-pages/page-[1-5]\.svg|/assets/(app_icon\.png|avatar_login\.webp|girl\.png|sakura\.png|not_found\.svg))$',
);

/// Ảnh từ server, từ gói ứng dụng hoặc từ kho offline. Lỗi thì gọi [onError].
class NetImage extends StatelessWidget {
  const NetImage(
    this.url, {
    super.key,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.label,
    this.onError,
    this.placeholder,
  });
  final String url;
  final BoxFit fit;
  final double? width, height;
  final String? label;
  final WidgetBuilder? onError;
  final Widget? placeholder;

  Widget _error(BuildContext context, [Object? _, StackTrace? _]) =>
      onError?.call(context) ??
      SizedBox(
        width: width,
        height: height,
        child: SvgPicture.asset(
          'assets/images/not_found.svg',
          width: width,
          height: height,
          excludeFromSemantics: true,
        ),
      );

  // SvgPicture tự tính cỡ theo tỉ lệ ảnh nên cần khung cố định bên ngoài.
  Widget _svg(BytesLoader loader) => SizedBox(
    width: width,
    height: height,
    child: SvgPicture(
      loader,
      fit: fit,
      width: width,
      height: height,
      semanticsLabel: label,
      errorBuilder: _error,
      placeholderBuilder: placeholder == null ? null : (_) => placeholder!,
    ),
  );

  Widget _raster(ImageProvider image) => Image(
    image: image,
    fit: fit,
    width: width,
    height: height,
    semanticLabel: label,
    excludeFromSemantics: label == null,
    gaplessPlayback: true,
    errorBuilder: _error,
    frameBuilder: placeholder == null
        ? null
        : (_, child, frame, sync) =>
              sync || frame != null ? child : placeholder!,
  );

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return _error(context);
    if (url.startsWith(offlineScheme)) {
      return _OfflineBytes(
        url,
        placeholder: placeholder,
        onError: _error,
        builder: (bytes) => _isSvg(bytes)
            ? _svg(SvgBytesLoader(bytes))
            : _raster(MemoryImage(bytes)),
      );
    }
    final svg = (Uri.tryParse(url)?.path ?? url).toLowerCase().endsWith('.svg');
    if (_bundled.hasMatch(url)) {
      final asset = bundledAsset(url);
      return svg ? _svg(SvgAssetLoader(asset)) : _raster(AssetImage(asset));
    }
    final address = app.api.absolute(url);
    if (svg) return _svg(SvgNetworkLoader(address, httpClient: app.api.client));
    ImageProvider image = NetworkImage(
      address,
      // Nguồn ảnh không bật CORS vẫn hiển thị được trên web.
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
    );
    final w = width;
    if (!kIsWeb && w != null && w.isFinite) {
      image = ResizeImage.resizeIfNeeded(
        (w * MediaQuery.devicePixelRatioOf(context) * 1.5).round(),
        null,
        image,
      );
    }
    return _raster(image);
  }
}

bool _isSvg(Uint8List bytes) {
  final head = String.fromCharCodes(bytes.take(400)).toLowerCase();
  return head.contains('<svg') || head.trimLeft().startsWith('<?xml');
}

class _OfflineBytes extends StatefulWidget {
  const _OfflineBytes(
    this.url, {
    required this.builder,
    required this.onError,
    this.placeholder,
  });
  final String url;
  final Widget Function(Uint8List) builder;
  final WidgetBuilder onError;
  final Widget? placeholder;
  @override
  State<_OfflineBytes> createState() => _OfflineBytesState();
}

class _OfflineBytesState extends State<_OfflineBytes> {
  late Future<Uint8List?> _bytes = app.offline.image(widget.url);

  @override
  void didUpdateWidget(_OfflineBytes old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _bytes = app.offline.image(widget.url);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _bytes,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return widget.placeholder ?? const SizedBox();
      }
      final data = snapshot.data;
      return data == null ? widget.onError(context) : widget.builder(data);
    },
  );
}
