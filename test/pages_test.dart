import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_truyen/pages/admin_page.dart';
import 'package:flutter_truyen/pages/reader_page.dart';
import 'package:flutter_truyen/services/services.dart';
import 'package:flutter_truyen/widgets/manga_card.dart';

import 'fake_server.dart';

void main() {
  late FakeServer server;
  setUp(() => server = FakeServer());

  const pages = [
    '/',
    '/genre',
    '/genre?g=Drama&page=9',
    '/search',
    '/search?q=khong-co',
    '/trending',
    '/follow',
    '/history',
    '/offline',
    '/settings',
    '/about',
    '/account',
    '/app/sign-up',
    '/comic/m1',
    '/comic/m31',
    '/comic/khong-co',
    '/comic/m1/chap-m1-c1',
    '/khong-ton-tai',
  ];
  for (final (name, size) in const [
    ('điện thoại nhỏ', Size(320, 640)),
    ('điện thoại', Size(375, 812)),
    ('máy tính bảng', Size(820, 1180)),
    ('máy tính', Size(1440, 900)),
  ]) {
    testWidgets('mọi trang vừa khung $name', (tester) async {
      final failures = <String, Object>{};
      for (final page in pages) {
        await tester.launch(server, page, size: size);
        final error = tester.takeException();
        if (error != null) failures[page] = error;
        await tester.close();
      }
      expect(failures, isEmpty);
    });
  }

  testWidgets('tìm kiếm, mở truyện và theo dõi', (tester) async {
    await tester.launch(server, '/search?q=số 12');
    expect(find.byType(MangaCard), findsOneWidget);
    await tester.tap(find.byType(MangaCard));
    await tester.settle();
    expect(find.text('Danh sách chương (2)'), findsOneWidget);
    await tester.tap(find.text('Theo dõi'));
    await tester.settle();
    expect(app.library.isFollowed('m12'), isTrue);
    expect(find.text('Đã theo dõi'), findsOneWidget);
    await tester.close();
  });

  testWidgets('lọc thể loại bỏ qua truyện thiếu thể loại', (tester) async {
    await tester.launch(server, '/genre');
    expect(find.text('31 truyện'), findsOneWidget);
    await tester.tap(find.text('Drama'));
    await tester.settle();
    expect(find.text('30 truyện'), findsOneWidget);
    await tester.close();
  });

  testWidgets('trình đọc: phím mũi tên, nhảy trang, lưu tiến độ', (
    tester,
  ) async {
    await tester.launch(server, '/comic/m1/chap-m1-c1');
    final state = tester.state<ReaderPageState>(find.byType(ReaderPage));
    expect(state.page, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.settle();
    expect(state.page, 1);
    state.setPage(4);
    await tester.settle();
    expect(app.library.lastRead('m1')!.page, 4);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 5000));
    await tester.settle();
    expect(state.page, lessThan(4));
    await tester.close();

    // Mở lại đúng trang đang đọc dở.
    final page = app.library.lastRead('m1')!.page;
    expect(page, lessThan(4));
  });

  testWidgets('trình đọc hai trang đi hai bước và đổi chiều', (tester) async {
    await tester.launch(server, '/comic/m1/chap-m1-c1');
    app.settings.update({'mode': 'double', 'direction': 'rtl'});
    await tester.settle();
    final state = tester.state<ReaderPageState>(find.byType(ReaderPage));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.settle();
    expect(state.page, 2);
    await tester.close();
  });

  testWidgets('tự sang chương khi hết trang', (tester) async {
    await tester.launch(server, '/comic/m1/chap-m1-c1');
    app.settings.update({'mode': 'single', 'autoNext': true});
    await tester.settle();
    tester.state<ReaderPageState>(find.byType(ReaderPage))
      ..setPage(4)
      ..movePage(1);
    await tester.settle();
    expect(
      tester.widget<ReaderPage>(find.byType(ReaderPage)).chapterId,
      'm1-c2',
    );
    await tester.close();
  });

  testWidgets('đăng nhập hiện hồ sơ', (tester) async {
    await tester.launch(server, '/account', size: const Size(375, 812));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'doc@example.com');
    await tester.enterText(fields.at(1), 'mat-khau-thu');
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.settle();
    expect(find.text('doc@example.com'), findsOneWidget);
    expect(find.text('Lưu hồ sơ'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.close();
  });

  testWidgets('độc giả không vào được quản trị', (tester) async {
    await tester.launch(server, '/admin', store: signedInStore());
    expect(find.byType(AdminPage), findsNothing);
    await tester.close();
  });

  testWidgets('quản trị: sửa truyện và chặn rời trang khi chưa lưu', (
    tester,
  ) async {
    server.role = 'admin';
    for (final size in const [Size(375, 812), Size(1280, 900)]) {
      await tester.launch(server, '/admin', size: size, store: signedInStore());
      expect(find.text('2.0 MB'), findsOneWidget);
      await tester.tap(find.text('Truyện & chương'));
      await tester.settle();
      await tester.tap(find.text('Truyện số 1'));
      await tester.settle();
      expect(tester.takeException(), isNull);
      await tester.enterText(
        find.widgetWithText(TextField, 'Tác giả 1'),
        'Tác giả mới',
      );
      await tester.settle();
      await tester.reveal(find.text('Bình luận'));
      await tester.tap(find.text('Bình luận'));
      await tester.settle();
      expect(find.text('Có thay đổi chưa lưu'), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await tester.settle();
      await tester.reveal(find.text('Lưu thay đổi'));
      await tester.tap(find.text('Lưu thay đổi'));
      await tester.settle();
      expect(
        server.bodies['PUT /api/admin/mangas/m1'],
        containsPair('author', 'Tác giả mới'),
      );
      await tester.close();
    }
  });
}
