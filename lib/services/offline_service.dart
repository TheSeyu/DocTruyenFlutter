import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;

import '../core/api.dart';
import '../models.dart';

class Download {
  Download(this.manga, this.chapter, this.savedAt, this.bytes);
  factory Download.fromJson(Json j) => Download(
    Manga.fromJson((j['manga'] as Map).cast()),
    ChapterDetail.fromJson((j['chapter'] as Map).cast()),
    j['savedAt'] as String,
    j['bytes'] as int,
  );
  final Manga manga;
  final ChapterDetail chapter;
  final String savedAt;
  final int bytes;
  String get key => '${manga.id}:${chapter.id}';
}

/// Đường dẫn ảnh đã tải: `offline:mã truyện:mã chương:số trang`.
const offlineScheme = 'offline:';

class OfflineService extends ChangeNotifier {
  OfflineService(this.api, this.records, this.partials, this.blobs) {
    _load();
  }
  final Api api;
  final Box<String> records, partials;
  final LazyBox<Uint8List> blobs;

  List<Download> downloads = [];
  String progress = '';
  bool busy = false;
  Completer<void>? _cancel;

  void _load() {
    downloads = [
      for (final v in records.values) Download.fromJson(jsonDecode(v)),
    ];
  }

  Future<Uint8List?> image(String url) =>
      blobs.get(url.substring(offlineScheme.length));

  Future<Uint8List> _fetch(String url, Duration timeout) async {
    if (url.startsWith('/demo-pages/') || url.startsWith('/assets/')) {
      try {
        final data = await rootBundle.load(bundledAsset(url));
        return Uint8List.sublistView(data);
      } on FlutterError {
        // Không có sẵn trong ứng dụng thì lấy từ server.
      }
    }
    final request = http.AbortableRequest(
      'GET',
      Uri.parse(api.absolute(url)),
      abortTrigger: _cancel!.future,
    );
    final response = await (() async => http.Response.fromStream(
      await api.client.send(request),
    ))().timeout(timeout);
    if (response.statusCode != 200) throw const FormatException('status');
    if (!(response.headers['content-type'] ?? '').startsWith('image/')) {
      throw const FormatException('type');
    }
    return response.bodyBytes;
  }

  /// Tải một chương. Các trang đã xong được giữ lại để lần sau tải tiếp.
  Future<bool> download(Manga manga, ChapterDetail chapter) async {
    if (busy) return false;
    busy = true;
    final cancel = _cancel = Completer<void>();
    final key = '${manga.id}:${chapter.id}';
    final images = jsonEncode(chapter.images);
    try {
      if (chapter.images.isEmpty) throw _Failure('Chương chưa có ảnh');
      var done = 0, bytes = 0;
      final old = partials.get(key);
      if (old != null) {
        final p = jsonDecode(old) as Json;
        if (p['images'] == images) {
          done = p['done'] as int;
          bytes = p['bytes'] as int;
        }
      }
      for (var i = done; i < chapter.images.length; i++) {
        _progress('Đang tải trang ${i + 1}/${chapter.images.length}');
        final Uint8List data;
        try {
          data = await _fetch(chapter.images[i], const Duration(seconds: 20));
        } on FormatException catch (e) {
          throw _Failure(
            e.message == 'type'
                ? 'Dữ liệu trang không phải ảnh'
                : 'Không tải được ảnh trang ${i + 1}',
          );
        }
        if (cancel.isCompleted) throw _Failure('');
        await blobs.put('$key:$i', data);
        bytes += data.length;
        await partials.put(
          key,
          jsonEncode({'images': images, 'done': i + 1, 'bytes': bytes}),
        );
      }
      try {
        final cover = await _fetch(manga.cover, const Duration(seconds: 3));
        await blobs.put('$key:cover', cover);
        bytes += cover.length;
      } catch (_) {
        if (cancel.isCompleted) rethrow; // Thiếu ảnh bìa vẫn đọc được.
      }
      await records.put(
        key,
        jsonEncode({
          'manga': manga.toJson(),
          'chapter': chapter.toJson(),
          'savedAt': DateTime.now().toUtc().toIso8601String(),
          'bytes': bytes,
        }),
      );
      await partials.delete(key);
      _load();
      _progress('Đã lưu chương để đọc offline');
      return true;
    } catch (e) {
      _progress(
        cancel.isCompleted
            ? 'Đã tạm dừng. Tải lại chương để tiếp tục'
            : e is _Failure
            ? e.message
            : 'Không đủ dung lượng hoặc nguồn ảnh không cho phép tải.',
      );
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  void _progress(String value) {
    progress = value;
    notifyListeners();
  }

  void cancel() {
    final c = _cancel;
    if (busy && c != null && !c.isCompleted) c.complete();
  }

  Future<void> remove(String key) async {
    await records.delete(key);
    await blobs.deleteAll(
      blobs.keys.where((k) => (k as String).startsWith('$key:')).toList(),
    );
    await blobs.compact();
    _load();
    notifyListeners();
  }

  /// Trả về null khi truyện chưa được tải.
  Manga? manga(String id) {
    final rows = downloads.where((d) => d.manga.id == id).toList();
    if (rows.isEmpty) return null;
    return rows.first.manga.withChapters(
      rows.map((r) => r.chapter.summary).toList()
        ..sort((a, b) => a.number.compareTo(b.number)),
    );
  }

  ChapterDetail? chapter(String mangaId, String id) {
    final key = '$mangaId:$id';
    final row = downloads.where((d) => d.key == key).firstOrNull;
    if (row == null) return null;
    final c = row.chapter;
    return ChapterDetail(
      id: c.id,
      mangaId: c.mangaId,
      title: c.title,
      number: c.number,
      images: [
        for (var i = 0; i < c.images.length; i++) '$offlineScheme$key:$i',
      ],
    );
  }
}

class _Failure implements Exception {
  _Failure(this.message);
  final String message;
}

/// Ảnh nằm sẵn trong bản web (/assets, /demo-pages) được đóng gói cùng ứng dụng.
String bundledAsset(String url) =>
    'assets${url.replaceFirst('/assets/', '/images/')}';
