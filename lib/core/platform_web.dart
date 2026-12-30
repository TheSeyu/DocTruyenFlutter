import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<bool> toggleFullscreen() async {
  try {
    if (web.document.fullscreenElement != null) {
      await web.document.exitFullscreen().toDart;
    } else {
      await web.document.documentElement!.requestFullscreen().toDart;
    }
    return true;
  } catch (_) {
    return false;
  }
}

/// Bản web gốc giữ nguyên toàn màn hình khi rời trình đọc.
Future<void> exitFullscreen() async {}

void Function() guardUnload(bool Function() dirty) {
  final listener = ((web.Event event) {
    if (dirty()) event.preventDefault();
  }).toJS;
  web.window.addEventListener('beforeunload', listener);
  return () => web.window.removeEventListener('beforeunload', listener);
}

void openSameTab(String url) => web.window.location.assign(url);
