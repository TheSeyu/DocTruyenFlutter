import '../core/api.dart';
import '../models.dart';
import 'offline_service.dart';

class MangaService {
  MangaService(this.api, this.offline);
  final Api api;
  final OfflineService offline;

  Future<List<Manga>> all() async =>
      jsonList((await api.get('/manga/'))['data']).map(Manga.fromJson).toList();

  Future<Manga> manga(String id) async {
    try {
      return Manga.fromJson(await api.get('/manga/$id'));
    } on ApiException {
      return offline.manga(id) ?? (throw ApiException());
    }
  }

  Future<ChapterDetail> chapter(String mangaId, String id) async {
    try {
      return ChapterDetail.fromJson(
        await api.get('/manga/$mangaId/chapters/$id'),
      );
    } on ApiException {
      return offline.chapter(mangaId, id) ?? (throw ApiException());
    }
  }

  Future<List<Manga>> search(String q) async {
    final query = q.trim().toLowerCase();
    if (query.isEmpty) return [];
    return [
      for (final m in await all())
        if ([
          m.title,
          m.author,
          m.genres,
        ].any((s) => s.toLowerCase().contains(query)))
          m,
    ];
  }

  /// Bảng xếp hạng kèm số lượt đọc.
  Future<List<({Manga manga, int views})>> trending(String period) async {
    final rank = jsonList((await api.get('/trending?period=$period'))['data']);
    final byId = {for (final m in await all()) m.id: m};
    return [
      for (final r in rank)
        if (byId[r['manga_id']] case final m?)
          (manga: m, views: (r['views'] as num).toInt()),
    ];
  }
}
