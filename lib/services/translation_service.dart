import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'settings_service.dart';

/// Bản dịch dùng chính câu tiếng Việt làm khóa, giống bản web.
class TranslationService extends ChangeNotifier {
  TranslationService(this.settings) {
    settings.addListener(_changed);
    _changed();
  }
  final SettingsService settings;
  String locale = 'vi';
  Map<String, String> _dict = {};
  List<String> _ordered = [];

  static Future<Map<String, dynamic>> _file(String name) async =>
      jsonDecode(await rootBundle.loadString('assets/i18n/$name.json'));

  Future<void> _changed() async {
    final next = settings.value.locale;
    if (next == locale) return;
    locale = next;
    if (next == 'vi') {
      _use({});
      return;
    }
    final code = {'en': 'en-US', 'ja': 'ja-JP', 'zh': 'zh-CN'}[next]!;
    final files = await Future.wait([
      _file('vi-VN'),
      _file(code),
      _file('port'),
    ]);
    if (locale != next) return;
    _use({
      for (final e in files[0].entries)
        if (e.value is String && files[1][e.key] is String)
          (e.value as String).trim(): files[1][e.key] as String,
      ...(files[2][next] as Map).cast<String, String>(),
    });
  }

  void _use(Map<String, String> dict) {
    _dict = dict;
    _ordered = dict.keys.where((k) => k.length > 8).toList()
      ..sort((a, b) => b.length - a.length);
    notifyListeners();
  }

  static final _symbols = RegExp(r'^[↓⚙▷♥♡★↳‹·\s]+|[›↗·\s]+$');

  String text(String? value) {
    if (value == null) return '';
    if (_dict.isEmpty) return value;
    final trimmed = value.trim();
    if (_dict[trimmed] case final hit?) return hit;
    final clean = trimmed.replaceAll(_symbols, '').trim();
    if (clean.isNotEmpty) {
      if (_dict[clean] case final hit?) return value.replaceFirst(clean, hit);
    }
    for (final key in _ordered) {
      if (trimmed.startsWith('$key ')) {
        return _dict[key]! + trimmed.substring(key.length);
      }
    }
    return value;
  }
}

class I18nScope extends InheritedNotifier<TranslationService> {
  const I18nScope({
    super.key,
    required TranslationService super.notifier,
    required super.child,
  });
}

extension Translate on BuildContext {
  String tr(String? value) =>
      dependOnInheritedWidgetOfExactType<I18nScope>()!.notifier!.text(value);
}
