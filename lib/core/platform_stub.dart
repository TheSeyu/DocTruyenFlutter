import 'package:flutter/services.dart';

bool _full = false;
Future<bool> toggleFullscreen() async {
  _full = !_full;
  await SystemChrome.setEnabledSystemUIMode(
    _full ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
  );
  return true;
}

Future<void> exitFullscreen() async {
  if (_full) await toggleFullscreen();
}

/// Ứng dụng native không có hộp thoại rời trang của trình duyệt.
void Function() guardUnload(bool Function() dirty) => () {};
void openSameTab(String url) {}
