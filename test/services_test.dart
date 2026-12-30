import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_truyen/core/format.dart';
import 'package:flutter_truyen/models.dart';
import 'package:flutter_truyen/services/offline_service.dart';
import 'package:flutter_truyen/services/services.dart';

import 'fake_server.dart';

Future<void> wait([int ms = 30]) => Future.delayed(Duration(milliseconds: ms));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeServer server;
  setUp(() => server = FakeServer());

  test('dữ liệu thiếu thể loại vẫn đọc được', () {
    expect(
      Manga.fromJson(FakeServer.manga(1, genres: null)).genreList,
      isEmpty,
    );
    expect(formatNumber(1.0), '1');
    expect(formatNumber(1.5), '1.5');
  });

  test('giờ thiếu múi giờ được hiểu là UTC', () {
    expect(
      parseDate('2026-05-01T18:30:00'),
      DateTime.utc(2026, 5, 1, 18, 30).toLocal(),
    );
    expect(parseDate('2026-05-01T18:30:00Z'), parseDate('2026-05-01T18:30:00'));
  });

  test('tên file xếp theo số', () {
    final names = ['10.png', '2.png', '1.png']..sort(compareNatural);
    expect(names, ['1.png', '2.png', '10.png']);
  });

  test('đăng nhập lưu phiên, sai mật khẩu báo lỗi của server', () async {
    await setUpApp(server);
    await expectLater(
      app.auth.login('doc@example.com', 'sai'),
      throwsA(predicate((e) => '$e'.contains('không đúng'))),
    );
    expect(app.auth.isLoggedIn, isFalse);
    await app.auth.login('doc@example.com', 'mat-khau-thu');
    expect(app.auth.isLoggedIn, isTrue);
    await app.auth.logout();
    expect(app.store.get('raiku_token'), isNull);
  });

  test('mất mạng giữ thao tác, có mạng thì gửi lại', () async {
    await setUpApp(server, store: signedInStore());
    await wait();
    server.offline = true;
    app.library.toggleFollow('m1');
    await wait();
    expect(app.library.isFollowed('m1'), isTrue);
    expect(app.library.hasPending, isTrue);
    server.offline = false;
    await app.library.sync();
    expect(server.follows, {'m1'});
    expect(app.library.hasPending, isFalse);
  });

  test('truyện đã gỡ không làm kẹt hàng đợi', () async {
    server.archived.add('m1');
    await setUpApp(server, store: signedInStore());
    await wait();
    app.library.toggleFollow('m1');
    app.library.toggleFollow('m2');
    await wait(100);
    expect(server.follows, {'m2'});
    expect(app.library.hasPending, isFalse);
    expect(app.library.follows, ['m2']);
  });

  test('dữ liệu của khách tách riêng và nhập được vào tài khoản', () async {
    await setUpApp(server);
    app.library.toggleFollow('m5');
    await app.auth.login('doc@example.com', 'mat-khau-thu');
    await wait();
    expect(app.library.follows, isEmpty);
    app.library.importGuest();
    await wait();
    expect(server.follows, {'m5'});
  });

  test('kéo thanh trượt chỉ gửi giá trị cuối', () async {
    await setUpApp(server, store: signedInStore());
    await wait();
    for (var w = 800; w <= 1000; w += 20) {
      app.settings.update({'width': w});
    }
    await wait(450);
    expect(server.settingsPuts, 1);
    expect(server.bodies['PUT /api/settings']['width'], 1000);
  });

  test('tải chương, đọc khi mất mạng rồi xóa', () async {
    await setUpApp(server);
    final manga = await app.manga.manga('m1');
    final chapter = await app.manga.chapter('m1', 'm1-c1');
    expect(await app.offline.download(manga, chapter), isTrue);
    server.offline = true;
    final saved = await app.manga.chapter('m1', 'm1-c1');
    expect(saved.images, hasLength(5));
    expect(saved.images.first, startsWith(offlineScheme));
    final bytes = await app.offline.image(saved.images[2]);
    expect(utf8.decode(bytes!), contains('<svg'));
    expect((await app.manga.manga('m1')).chapters, hasLength(1));
    await app.offline.remove('m1:m1-c1');
    expect(app.offline.downloads, isEmpty);
    expect(app.offline.blobs.keys, isEmpty);
  });

  test('dịch theo câu tiếng Việt và giữ ký hiệu', () async {
    await setUpApp(server);
    app.settings.update({'locale': 'en'});
    await wait(200);
    expect(app.i18n.text('Cuộn dọc'), 'Vertical scrolling');
    expect(app.i18n.text('Chương 2'), endsWith(' 2'));
    expect(app.i18n.text('Truyện số 1'), 'Truyện số 1');
  });
}
