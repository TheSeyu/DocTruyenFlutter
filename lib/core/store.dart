import 'dart:convert';
import 'dart:math';

import 'package:hive_ce/hive_ce.dart';

/// Tương đương localStorage của bản web.
abstract class Store {
  String? get(String key);
  void set(String key, String value);
  void remove(String key);

  T readJson<T>(String key, T fallback) {
    try {
      final value = jsonDecode(get(key) ?? 'null');
      return value is T ? value : fallback;
    } on FormatException {
      return fallback;
    }
  }

  void writeJson(String key, Object? value) => set(key, jsonEncode(value));
}

class HiveStore extends Store {
  HiveStore(this.box);
  final Box<String> box;
  @override
  String? get(String key) => box.get(key);
  @override
  void set(String key, String value) => box.put(key, value);
  @override
  void remove(String key) => box.delete(key);
}

class MemoryStore extends Store {
  final data = <String, String>{};
  @override
  String? get(String key) => data[key];
  @override
  void set(String key, String value) => data[key] = value;
  @override
  void remove(String key) => data.remove(key);
}

String uuid() {
  final random = Random.secure();
  final b = List.generate(16, (_) => random.nextInt(256));
  b[6] = b[6] & 0x0f | 0x40;
  b[8] = b[8] & 0x3f | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
