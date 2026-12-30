typedef Json = Map<String, dynamic>;

String _str(Object? v) => v?.toString() ?? '';
num _num(Object? v) => v is num ? v : num.tryParse('$v') ?? 0;
List<Json> jsonList(Object? v) => [
  if (v is List)
    for (final e in v)
      if (e is Map) e.cast<String, dynamic>(),
];

/// Số chương 1.0 hiển thị là "1", 1.5 giữ nguyên.
String formatNumber(num n) =>
    n == n.roundToDouble() ? n.toInt().toString() : n.toString();

class Chapter {
  Chapter({
    required this.id,
    required this.title,
    required this.number,
    this.createdAt,
  });
  factory Chapter.fromJson(Json j) => Chapter(
    id: _str(j['id']),
    title: _str(j['title']),
    number: _num(j['chapter_number']),
    createdAt: j['created_at'] as String?,
  );
  final String id, title;
  final num number;
  final String? createdAt;

  String get label => title.isEmpty ? 'Chương ${formatNumber(number)}' : title;
  Json toJson() => {
    'id': id,
    'title': title,
    'chapter_number': number,
    'created_at': createdAt,
  };
}

class Manga {
  Manga({
    required this.id,
    required this.title,
    this.description = '',
    this.author = '',
    this.cover = '',
    this.genres = '',
    this.status = '',
    this.chapters = const [],
    this.latestChapter,
  });
  factory Manga.fromJson(Json j) => Manga(
    id: _str(j['id']),
    title: _str(j['title']),
    description: _str(j['description']),
    author: _str(j['author']),
    cover: _str(j['cover_image_url']),
    genres: _str(j['genres']),
    status: _str(j['status']),
    chapters: jsonList(j['chapters']).map(Chapter.fromJson).toList(),
    latestChapter: j['latest_chapter'] is Map
        ? Chapter.fromJson((j['latest_chapter'] as Map).cast())
        : null,
  );
  final String id, title, description, author, cover, genres, status;
  final List<Chapter> chapters;
  final Chapter? latestChapter;

  List<String> get genreList => genres
      .split(',')
      .map((g) => g.trim())
      .where((g) => g.isNotEmpty)
      .toList();
  List<Chapter> get sortedChapters =>
      [...chapters]..sort((a, b) => a.number.compareTo(b.number));

  Manga withChapters(List<Chapter> value) => Manga(
    id: id,
    title: title,
    description: description,
    author: author,
    cover: cover,
    genres: genres,
    status: status,
    chapters: value,
    latestChapter: latestChapter,
  );
  Json toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'author': author,
    'cover_image_url': cover,
    'genres': genres,
    'status': status,
  };
}

class ChapterDetail {
  ChapterDetail({
    required this.id,
    required this.mangaId,
    required this.title,
    required this.number,
    required this.images,
  });
  factory ChapterDetail.fromJson(Json j) => ChapterDetail(
    id: _str(j['id']),
    mangaId: _str(j['manga_id']),
    title: _str(j['title']),
    number: _num(j['chapter_number']),
    images: [for (final i in jsonList(j['images'])) _str(i['image_url'])],
  );
  final String id, mangaId, title;
  final num number;
  final List<String> images;

  String get label => title.isEmpty ? 'Chương ${formatNumber(number)}' : title;
  Chapter get summary => Chapter(id: id, title: title, number: number);
  Json toJson() => {
    'id': id,
    'manga_id': mangaId,
    'title': title,
    'chapter_number': number,
    'images': [
      for (final url in images) {'image_url': url},
    ],
  };
}

class HistoryItem {
  HistoryItem({
    required this.mangaId,
    required this.mangaTitle,
    required this.coverUrl,
    required this.chapterId,
    required this.chapterTitle,
    required this.readAt,
    this.page = 0,
  });
  factory HistoryItem.fromJson(Json j) => HistoryItem(
    mangaId: _str(j['mangaId']),
    mangaTitle: _str(j['mangaTitle']),
    coverUrl: _str(j['coverUrl']),
    chapterId: _str(j['chapterId']),
    chapterTitle: _str(j['chapterTitle']),
    readAt: _str(j['readAt']),
    page: _num(j['page']).toInt(),
  );
  final String mangaId, mangaTitle, coverUrl, chapterId, chapterTitle, readAt;
  final int page;
  Json toJson() => {
    'mangaId': mangaId,
    'mangaTitle': mangaTitle,
    'coverUrl': coverUrl,
    'chapterId': chapterId,
    'chapterTitle': chapterTitle,
    'readAt': readAt,
    'page': page,
  };
}

class User {
  User({
    required this.id,
    required this.email,
    this.fullName = '',
    this.avatarUrl = '',
    this.birthday = '',
    this.gender,
    this.role = 'reader',
  });
  factory User.fromJson(Json j) => User(
    id: _str(j['id']),
    email: _str(j['email']),
    fullName: _str(j['full_name']),
    avatarUrl: _str(j['avatar_url']),
    birthday: _str(j['birthday']),
    gender: j['genre'] as bool?,
    role: j['role'] as String? ?? 'reader',
  );
  final String id, email, fullName, avatarUrl, birthday, role;
  final bool? gender;
  bool get isStaff => role == 'admin' || role == 'editor';
  Json toJson() => {
    'id': id,
    'email': email,
    'full_name': fullName,
    'avatar_url': avatarUrl,
    'birthday': birthday,
    'genre': gender,
    'role': role,
  };
}

class Notice {
  Notice(this.id, this.title, this.desc, this.time, this.mangaId, this.read);
  factory Notice.fromJson(Json j) => Notice(
    _str(j['id']),
    _str(j['title']),
    _str(j['desc']),
    _str(j['time']),
    _str(j['manga_id']),
    j['read'] == true,
  );
  final String id, title, desc, time, mangaId;
  final bool read;
  Notice asRead() => Notice(id, title, desc, time, mangaId, true);
}

class Comment {
  Comment.fromJson(Json j)
    : id = _str(j['id']),
      parentId = j['parent_id'] as String?,
      body = _str(j['body']),
      createdAt = _str(j['created_at']),
      userId = _str(j['user_id']),
      name = _str(j['name']),
      avatarUrl = _str(j['avatar_url']),
      likes = _num(j['likes']).toInt(),
      liked = j['liked'] == true;
  final String id, body, createdAt, userId, name, avatarUrl;
  final String? parentId;
  final int likes;
  final bool liked;
}
