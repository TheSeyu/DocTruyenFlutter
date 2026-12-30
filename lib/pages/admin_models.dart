import '../models.dart';

class CmsPageImage {
  CmsPageImage(this.url, [this.id]);
  final String url;
  final String? id;
  Json toJson() => {'id': id, 'image_url': url};
}

class CmsChapter {
  CmsChapter.fromJson(Json j)
    : id = j['id'] as String,
      title = j['title'] as String? ?? '',
      number = j['chapter_number'] as num,
      published = j['published'] == true,
      archived = j['archived'] == true,
      version = j['version'] as int,
      pageCount = j['page_count'] as int? ?? 0,
      images = [
        for (final i in jsonList(j['images']))
          CmsPageImage(i['image_url'] as String, i['id'] as String?),
      ];
  final String id, title;
  final num number;
  final bool published, archived;
  final int version, pageCount;
  final List<CmsPageImage> images;
  String get state => archived
      ? 'Thùng rác'
      : published
      ? 'Đã xuất bản'
      : 'Nháp';
}

class CmsManga {
  CmsManga.fromJson(Json j)
    : id = j['id'] as String,
      title = j['title'] as String? ?? '',
      description = j['description'] as String? ?? '',
      author = j['author'] as String? ?? '',
      genres = j['genres'] as String? ?? '',
      status = j['status'] as String? ?? '',
      cover = j['cover_image_url'] as String? ?? '',
      published = j['published'] == true,
      archived = j['archived'] == true,
      version = j['version'] as int,
      chapterCount = j['chapter_count'] as int? ?? 0,
      chapters = jsonList(j['chapters']).map(CmsChapter.fromJson).toList();
  final String id, title, description, author, genres, status, cover;
  final bool published, archived;
  final int version, chapterCount;
  final List<CmsChapter> chapters;
  String get state => archived
      ? 'Thùng rác'
      : published
      ? 'Đã xuất bản'
      : 'Bản nháp';
}

const roles = {
  'reader': 'Độc giả',
  'editor': 'Biên tập viên',
  'admin': 'Quản trị viên',
};

const auditLabels = {
  'manga.create': 'Thêm truyện',
  'manga.update': 'Cập nhật truyện',
  'chapter.create': 'Thêm chương',
  'chapter.update': 'Cập nhật chương',
  'media.upload': 'Tải ảnh lên',
  'role.reader': 'Chuyển thành độc giả',
  'role.editor': 'Cấp quyền biên tập',
  'role.admin': 'Cấp quyền quản trị',
  'comment.hide': 'Ẩn bình luận',
  'comment.restore': 'Hiện lại bình luận',
};
