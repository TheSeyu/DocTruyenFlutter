import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_server.dart';

/// Dùng font thật để kiểm tra tràn khung đúng như khi chạy ứng dụng.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fonts = jsonDecode(await rootBundle.loadString('FontManifest.json'));
  for (final font in fonts as List) {
    final loader = FontLoader(font['family'] as String);
    for (final f in font['fonts'] as List) {
      loader.addFont(rootBundle.load(f['asset'] as String));
    }
    await loader.load();
  }
  tearDownAll(cleanUpStorage);
  await testMain();
}
