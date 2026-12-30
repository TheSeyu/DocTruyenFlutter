import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Mọi nhãn trong mã nguồn phải có đủ bản dịch.
void main() {
  test('không thiếu bản dịch', () {
    Map<String, dynamic> read(String name) =>
        jsonDecode(File('assets/i18n/$name.json').readAsStringSync());
    final vi = read('vi-VN'), port = read('port');
    final used = <String>{};
    final literal = RegExp(r"tr\(\s*'((?:[^'\\]|\\.)+)'");
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      for (final m in literal.allMatches(f.readAsStringSync())) {
        if (!m[1]!.contains(r'$')) used.add(m[1]!);
      }
    }
    expect(used.length, greaterThan(80));
    final edge = RegExp(r'^[‹·\s]+|[›↗·\s]+$');
    for (final (locale, code) in const [
      ('en', 'en-US'),
      ('ja', 'ja-JP'),
      ('zh', 'zh-CN'),
    ]) {
      final target = read(code);
      final known = {
        for (final e in vi.entries)
          if (e.value is String && target[e.key] is String)
            (e.value as String).trim(),
        ...(port[locale] as Map).keys,
      };
      final missing = [
        for (final s in used)
          if (!known.contains(s) && !known.contains(s.replaceAll(edge, ''))) s,
      ];
      expect(missing, isEmpty, reason: locale);
    }
  });
}
