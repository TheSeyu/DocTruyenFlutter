import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_truyen/core/api.dart';
import 'package:flutter_truyen/core/store.dart';
import 'package:flutter_truyen/main.dart';
import 'package:flutter_truyen/router.dart';
import 'package:flutter_truyen/services/offline_service.dart';
import 'package:flutter_truyen/services/services.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Server Flask giả lập trong bộ nhớ.
class FakeServer {
  FakeServer() {
    client = MockClient(_handle);
  }
  late final http.Client client;
  bool offline = false;
  final calls = <String>[];
  final archived = <String>{};
  final follows = <String>{};
  final bodies = <String, dynamic>{};
  String role = 'reader';
  int settingsPuts = 0;

  /// Mã lỗi trả về cho AI gợi ý, null là thành công.
  int? aiError;

  /// Giữ câu trả lời của AI để kiểm tra trạng thái đang tải.
  Completer<void>? aiGate;

  static const user = {'id': 'u1', 'email': 'doc@example.com'};
  Map<String, dynamic> get userJson => {
    ...user,
    'full_name': 'Độc giả thử',
    'avatar_url': '/assets/avatar_login.webp',
    'role': role,
    'genre': null,
    'birthday': null,
  };

  static Map<String, dynamic> manga(
    int i, {
    Object? genres = 'Hành Động, Drama',
  }) => {
    'id': 'm$i',
    'title': 'Truyện số $i',
    'description': 'Mô tả của truyện $i',
    'author': 'Tác giả $i',
    'cover_image_url': '/assets/not_found.svg',
    'genres': genres,
    'status': i.isEven ? 'Hoàn thành' : 'Đang tiến hành',
    'latest_chapter': {
      'id': 'm$i-c2',
      'title': 'Chương 2',
      'chapter_number': 2.0,
      'created_at': '2026-05-01T18:30:00',
    },
  };

  late List<Map<String, dynamic>> mangas = [
    for (var i = 1; i <= 30; i++) manga(i),
    manga(31, genres: null),
  ];

  Future<http.Response> _handle(http.Request r) async {
    if (offline) throw http.ClientException('offline');
    final path = r.url.path;
    calls.add('${r.method} $path');
    if (r.body.isNotEmpty) bodies['${r.method} $path'] = jsonDecode(r.body);
    http.Response json(Object? body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json'},
    );
    final parts = path.split('/').skip(2).toList();
    final signedIn = r.headers['Authorization'] == 'Bearer token';
    switch (parts) {
      case ['auth', 'oauth', 'providers']:
        return json({'data': [], 'password_reset': false});
      case ['auth', 'login']:
        final ok = jsonDecode(r.body)['password'] == 'mat-khau-thu';
        return ok
            ? json({'access_token': 'token', 'user': userJson})
            : json({'message': 'Email hoặc mật khẩu không đúng'}, 401);
      case ['auth', 'me']:
        return signedIn ? json(userJson) : json({'msg': 'x'}, 401);
      case ['auth', 'logout']:
        return json({});
      case ['settings']:
        if (r.method == 'PUT') settingsPuts++;
        return json({});
      case ['notifications']:
        return json({
          'data': [
            {
              'id': 'm1-c2',
              'title': 'Truyện số 1',
              'desc': 'Chương 2',
              'time': '2026-05-01T18:30:00Z',
              'read': false,
              'manga_id': 'm1',
            },
          ],
        });
      case ['notifications', 'read']:
        return json({});
      case ['library']:
        return json({'follows': follows.toList(), 'history': []});
      case ['library', 'follow', final id]:
        if (archived.contains(id)) return json({'message': 'x'}, 404);
        jsonDecode(r.body)['followed'] == true
            ? follows.add(id)
            : follows.remove(id);
        return json({});
      case ['library', 'history', _]:
      case ['reads', _, _]:
        return json({});
      case ['ai', 'recommend']:
        await aiGate?.future;
        if (aiError case final code?) return json({'message': 'Lỗi AI'}, code);
        return json({
          'model': 'test',
          'summary': 'Ba bộ hợp với bạn',
          'recommendations': [
            for (final i in [3, 31])
              {
                ...manga(i, genres: i == 31 ? '' : 'Hành Động, Drama'),
                'match_score': 95,
                'reason':
                    'Lý do chọn truyện $i vì nhịp truyện nhanh và cuốn hút',
                'latest_chapter_number': i == 31 ? null : 2.0,
              },
          ],
        });
      case ['trending']:
        return json({
          'data': [
            {'manga_id': 'm3', 'views': 9},
            {'manga_id': 'da-xoa', 'views': 5},
          ],
        });
      case ['manga', '']:
        return json({'data': mangas});
      case ['manga', final id]:
        final m = mangas.where((m) => m['id'] == id).firstOrNull;
        if (m == null) return json({'message': 'Không tìm thấy'}, 404);
        return json({
          ...m,
          'chapters': [
            for (final n in [2.0, 1.0])
              {
                'id': '$id-c${n.toInt()}',
                'title': 'Chương ${n.toInt()}',
                'chapter_number': n,
                'created_at': '2026-05-01T18:30:00',
              },
          ],
        });
      case ['manga', final id, 'chapters', final chapter]:
        return json({
          'id': chapter,
          'manga_id': id,
          'title': 'Chương ${chapter.split('-c').last}',
          'chapter_number': int.parse(chapter.split('-c').last),
          'images': [
            for (var i = 1; i <= 5; i++)
              {'image_url': '/demo-pages/page-$i.svg', 'page_number': i},
          ],
        });
      case ['manga', _, 'comments']:
        return r.method == 'POST'
            ? json({}, 201)
            : json({'data': [], 'total': 0, 'pages': 0});
      case ['manga', _, 'rating']:
        return json({'average': 4.5, 'count': 2, 'mine': 4});
      case ['admin', 'dashboard']:
        return json({
          'mangas': 31,
          'published': 30,
          'chapters': 62,
          'users': 3,
          'media': 5,
          'media_bytes': 2097152,
        });
      case ['admin', 'mangas']:
        return json({
          'data': [cms()],
          'total': 1,
          'pages': 1,
        });
      case ['admin', 'mangas', 'm1']:
        return json({
          ...cms(),
          if (r.method == 'PUT') ...jsonDecode(r.body),
          'version': 2,
        });
    }
    return json({'message': 'Không tìm thấy'}, 404);
  }

  Map<String, dynamic> cms() => {
    ...manga(1),
    'published': true,
    'archived': false,
    'version': 1,
    'chapter_count': 0,
    'chapters': [],
  };
}

int _boxes = 0;
Directory? _temp;

/// Đóng và xóa kho lưu tạm sau khi chạy xong một file test.
Future<void> cleanUpStorage() async {
  await Hive.close();
  await _temp?.delete(recursive: true);
}

/// Mở kho lưu trên ổ đĩa tạm; phải gọi ngoài vùng thời gian giả của testWidgets.
Future<OfflineService> openOffline(Api api) async {
  final dir = _temp ??= await Directory.systemTemp.createTemp('raiku-test');
  Hive.init(dir.path);
  final n = _boxes++;
  return OfflineService(
    api,
    await Hive.openBox<String>('downloads$n'),
    await Hive.openBox<String>('partials$n'),
    await Hive.openLazyBox<Uint8List>('blobs$n'),
  );
}

Future<Services> setUpApp(FakeServer server, {Store? store}) async {
  final api = Api(client: server.client, server: 'http://test');
  return app = Services(api, store ?? MemoryStore(), await openOffline(api));
}

extension Pump on WidgetTester {
  Future<void> launch(
    FakeServer server,
    String location, {
    Size size = const Size(1280, 900),
    Store? store,
  }) async {
    view.physicalSize = size;
    view.devicePixelRatio = 1;
    addTearDown(view.reset);
    await runAsync(() => setUpApp(server, store: store));
    await pumpWidget(RaikuApp(router: buildRouter(initialLocation: location)));
    await settle();
  }

  /// pumpAndSettle không dùng được vì hoa trang trí quay liên tục.
  Future<void> settle([int times = 8]) async {
    for (var i = 0; i < times; i++) {
      await runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await pump(const Duration(milliseconds: 100));
    }
  }

  /// Cuộn widget vào giữa màn hình để không nằm dưới đầu trang hay thanh tab.
  Future<void> reveal(Finder finder) async {
    await Scrollable.ensureVisible(element(finder), alignment: .5);
    await settle();
  }

  Future<void> close() async {
    await pumpWidget(const SizedBox());
    await pump(const Duration(seconds: 1));
  }
}

MemoryStore signedInStore() => MemoryStore()
  ..set('raiku_token', 'token')
  ..writeJson('raiku_user', {...FakeServer.user, 'role': 'reader'});
