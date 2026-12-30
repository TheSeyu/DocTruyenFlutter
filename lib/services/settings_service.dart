import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/api.dart';
import '../core/store.dart';
import '../models.dart';
import 'auth_service.dart';

class ReaderPrefs {
  const ReaderPrefs({
    this.mode = 'vertical',
    this.direction = 'ltr',
    this.width = 800,
    this.zoom = 100,
    this.brightness = 100,
    this.autoNext = false,
    this.notifications = true,
    this.locale = 'vi',
  });
  factory ReaderPrefs.fromJson(Json j) {
    const d = ReaderPrefs();
    String pick(String key, List<String> allowed, String fallback) =>
        allowed.contains(j[key]) ? j[key] as String : fallback;
    int number(String key, int min, int max, int fallback) =>
        j[key] is num ? (j[key] as num).round().clamp(min, max) : fallback;
    return ReaderPrefs(
      mode: pick('mode', ['vertical', 'single', 'double'], d.mode),
      direction: pick('direction', ['ltr', 'rtl'], d.direction),
      width: number('width', 320, 1600, d.width),
      zoom: number('zoom', 50, 200, d.zoom),
      brightness: number('brightness', 30, 100, d.brightness),
      autoNext: j['autoNext'] is bool ? j['autoNext'] as bool : d.autoNext,
      notifications: j['notifications'] is bool
          ? j['notifications'] as bool
          : d.notifications,
      locale: pick('locale', ['vi', 'en', 'ja', 'zh'], d.locale),
    );
  }
  final String mode, direction, locale;
  final int width, zoom, brightness;
  final bool autoNext, notifications;
  bool get rtl => direction == 'rtl';
  int get step => mode == 'double' ? 2 : 1;
  Json toJson() => {
    'mode': mode,
    'direction': direction,
    'width': width,
    'zoom': zoom,
    'brightness': brightness,
    'autoNext': autoNext,
    'notifications': notifications,
    'locale': locale,
  };
}

class SettingsService extends ChangeNotifier {
  SettingsService(this.api, this.auth, this.store) {
    auth.addListener(_userChanged);
    _userChanged();
  }
  final Api api;
  final AuthService auth;
  final Store store;

  ReaderPrefs value = const ReaderPrefs();
  String message = '';
  String _key = 'raiku_settings_guest';
  final _saving = <String>{};
  Timer? _debounce;

  void _userChanged() {
    final key = 'raiku_settings_${auth.user?.id ?? 'guest'}';
    _key = key;
    value = ReaderPrefs.fromJson(store.readJson<Json>(key, {}));
    notifyListeners();
    if (auth.user == null) return;
    if (_dirty(key)) {
      unawaited(save());
    } else {
      unawaited(_pull(key));
    }
  }

  bool _dirty(String key) => store.get('${key}_dirty') != null;

  Future<void> _pull(String key) async {
    try {
      final j = await api.get('/settings', auth: true);
      if (_key == key && !_dirty(key)) {
        _apply(ReaderPrefs.fromJson((j as Map).cast()));
      }
    } on ApiException {
      // Dùng cài đặt đã lưu trên thiết bị.
    }
  }

  void _apply(ReaderPrefs next) {
    value = next;
    store.writeJson(_key, next.toJson());
    notifyListeners();
  }

  void update(Json changes) {
    _apply(ReaderPrefs.fromJson({...value.toJson(), ...changes}));
    if (!auth.isLoggedIn) return;
    // Kéo thanh trượt tạo nhiều thay đổi liên tiếp: chỉ gửi giá trị cuối.
    store.set('${_key}_dirty', '1');
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), save);
  }

  void retry() {
    if (_dirty(_key)) unawaited(save());
  }

  Future<void> save() async {
    if (!auth.isLoggedIn) return;
    final key = _key;
    store.set('${key}_dirty', '1');
    if (!_saving.add(key)) return;
    final sent = jsonEncode(value.toJson());
    try {
      await api.put('/settings', value.toJson());
      _saving.remove(key);
      if (_key != key) return;
      if (jsonEncode(value.toJson()) != sent) return await save();
      store.remove('${key}_dirty');
      message = 'Đã lưu cài đặt';
    } on ApiException {
      _saving.remove(key);
      if (_key != key) return;
      message = 'Đã lưu trên thiết bị, chờ đồng bộ';
    }
    notifyListeners();
  }

  void reset() => update(const ReaderPrefs().toJson());
}
