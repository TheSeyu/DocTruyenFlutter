import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_truyen/core/api.dart';
import 'package:flutter_truyen/core/store.dart';
import 'package:flutter_truyen/models.dart';
import 'package:flutter_truyen/pages/admin_models.dart';
import 'package:flutter_truyen/services/services.dart';

import 'fake_server.dart';

/// Gọi thẳng server Flask thật. Test này GHI dữ liệu nên chỉ chạy khi chỉ định
/// một server thử nghiệm và tài khoản quản trị của nó:
///   flutter test test/live_test.dart --dart-define=LIVE_URL=http://127.0.0.1:5000
///     --dart-define=LIVE_EMAIL=... --dart-define=LIVE_PASSWORD=...
const _url = String.fromEnvironment('LIVE_URL');
const _email = String.fromEnvironment('LIVE_EMAIL');
const _password = String.fromEnvironment('LIVE_PASSWORD');

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

Future<Services> _open([Store? store]) async {
  final api = Api(server: _url);
  return app = Services(api, store ?? MemoryStore(), await openOffline(api));
}

void main() {
  test('đi hết các chức năng với server thật', () async {
    HttpOverrides.global = null;
    await _open();
    await expectLater(
      app.auth.login(_email, 'sai-mat-khau'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
    await app.auth.login(_email, _password);
    expect(app.auth.user!.isStaff, isTrue);

    // Quản trị: tạo truyện, tải ảnh, tạo chương, xuất bản.
    final api = app.api;
    final title = 'Truyện live ${DateTime.now().millisecondsSinceEpoch}';
    var manga = CmsManga.fromJson(
      await api.post('/admin/mangas', {'title': title}, auth: true),
    );
    final media = jsonList(
      (await api.upload('/admin/media', [
        (name: 'bia.png', bytes: _png),
        (name: 'trang 2.png', bytes: _png),
      ]))['data'],
    );
    expect(media, hasLength(2));
    var chapter = CmsChapter.fromJson(
      await api.post('/admin/mangas/${manga.id}/chapters', {
        'title': 'Mở đầu',
        'chapter_number': 1.5,
      }, auth: true),
    );
    chapter = CmsChapter.fromJson(
      await api.put('/admin/chapters/${chapter.id}', {
        'title': 'Mở đầu',
        'chapter_number': 1.5,
        'images': [for (final m in media) CmsPageImage(m['url']).toJson()],
        'version': chapter.version,
        'published': true,
      }),
    );
    expect(chapter.images, hasLength(2));
    manga = CmsManga.fromJson(
      await api.get('/admin/mangas/${manga.id}', auth: true),
    );
    final old = manga.version;
    manga = CmsManga.fromJson(
      await api.put('/admin/mangas/${manga.id}', {
        'title': title,
        'author': 'Tác giả',
        'description': 'Mô tả',
        'genres': 'Hành Động',
        'status': 'Đang tiến hành',
        'cover_image_url': media.first['url'],
        'version': manga.version,
        'published': true,
      }),
    );
    // Lưu bằng phiên bản cũ phải bị từ chối, không ghi đè người khác.
    await expectLater(
      api.put('/admin/mangas/${manga.id}', {'title': 'x', 'version': old}),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 409)),
    );

    // Độc giả: xem, tải offline, theo dõi, lịch sử, đồng bộ sang máy khác.
    expect((await app.manga.search(title)).single.id, manga.id);
    final detail = await app.manga.manga(manga.id);
    final pages = await app.manga.chapter(manga.id, chapter.id);
    expect(detail.sortedChapters.single.number, 1.5);
    expect(pages.images, hasLength(2));
    expect(await app.offline.download(detail, pages), isTrue);
    final saved = app.offline.chapter(manga.id, chapter.id)!;
    final original = await api.client.get(
      Uri.parse(api.absolute(pages.images[1])),
    );
    expect(await app.offline.image(saved.images[1]), original.bodyBytes);
    app.library.toggleFollow(manga.id);
    app.library.saveHistory(
      HistoryItem(
        mangaId: manga.id,
        mangaTitle: title,
        coverUrl: manga.cover,
        chapterId: chapter.id,
        chapterTitle: 'Chương 1.5',
        readAt: DateTime.now().toUtc().toIso8601String(),
        page: 1,
      ),
    );
    await app.library.recordRead(manga.id, chapter.id);
    app.settings.update({'width': 820, 'mode': 'double'});
    await Future<void>.delayed(const Duration(milliseconds: 800));
    expect(app.library.hasPending, isFalse, reason: app.library.syncMessage);
    expect(
      (await app.manga.trending('day')).map((r) => r.manga.id),
      contains(manga.id),
    );

    // Bình luận và đánh giá.
    await api.post('/manga/${manga.id}/comments', {'body': 'Hay'}, auth: true);
    final comments = jsonList(
      (await api.get('/manga/${manga.id}/comments', auth: true))['data'],
    ).map(Comment.fromJson).toList();
    expect(comments.single.body, 'Hay');
    await api.put('/manga/${manga.id}/rating', {'score': 5});

    // Hồ sơ.
    await app.auth.updateProfile({
      'full_name': 'Tên mới',
      'avatar_url': '/assets/avatar_login.webp',
      'birthday': '2000-02-03',
      'genre': false,
    });

    final token = app.auth.token!;
    await _open(MemoryStore()..set('raiku_token', token));
    await app.auth.refreshUser();
    await Future<void>.delayed(const Duration(milliseconds: 800));
    expect(app.auth.user!.fullName, 'Tên mới');
    expect(app.auth.user!.birthday, startsWith('2000-02-03'));
    expect(app.auth.user!.gender, isFalse);
    expect(app.library.isFollowed(manga.id), isTrue);
    expect(app.library.lastRead(manga.id)!.page, 1);
    expect(app.settings.value.width, 820);
    expect(app.settings.value.mode, 'double');
    app.settings.reset();
    await app.notices.refresh();
    expect(app.notices.error, isEmpty);

    // Dọn: đưa truyện thử vào thùng rác. Truyện đã gỡ không làm kẹt đồng bộ.
    await api.put('/admin/mangas/${manga.id}', {
      'title': title,
      'archived': true,
      'version': manga.version,
    });
    app.library.toggleFollow(manga.id);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    expect(app.library.hasPending, isFalse);
    await app.auth.logout();
    await expectLater(
      (Api(server: _url)..token = () => token).get('/auth/me', auth: true),
      throwsA(isA<ApiException>()),
    );
  }, skip: _url.isEmpty ? 'Cần --dart-define=LIVE_URL' : false);
}
