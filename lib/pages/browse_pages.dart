import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/nav.dart';
import '../core/theme.dart';
import '../models.dart';
import '../services/services.dart';
import '../services/translation_service.dart';
import '../widgets/app_page.dart';
import '../widgets/common.dart';
import '../widgets/manga_card.dart';
import '../widgets/net_image.dart';

const _perPage = 24;
int _pageCount(int total) => (total / _perPage).ceil();
int _pageOf(Uri uri) => int.tryParse(uri.queryParameters['page'] ?? '') ?? 1;
List<Manga> _slice(List<Manga> list, int page) =>
    list.skip((page - 1) * _perPage).take(_perPage).toList();

Widget _box(Widget child) => SliverToBoxAdapter(child: child);

class GenrePage extends StatefulWidget {
  const GenrePage(this.uri, {super.key});
  final Uri uri;
  @override
  State<GenrePage> createState() => _GenrePageState();
}

class _GenrePageState extends State<GenrePage> {
  static const _all = 'Tất cả';
  List<Manga> _mangas = [];
  List<String> _genres = [
    'Hành Động',
    'Phiêu Lưu',
    'Hài Hước',
    'Siêu Nhiên',
    'Học Đường',
    'Lãng Mạn',
    'Giả Tưởng',
    'Drama',
    'Điệp Viên',
    'Gia Đình',
  ];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _mangas = await app.manga.all();
      _genres = {for (final m in _mangas) ...m.genreList}.toList();
    } on ApiException {
      _error = 'Không tải được danh sách truyện.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Map<String, String> get _query => widget.uri.queryParameters;
  String get _genre => _query['g'] ?? _all;

  void _filter(Map<String, String?> changes) {
    final next = {..._query};
    changes.forEach(
      (k, v) => v == null || v.isEmpty ? next.remove(k) : next[k] = v,
    );
    final uri = Uri(
      path: '/genre',
      queryParameters: next.isEmpty ? null : next,
    );
    context.go(uri.toString());
  }

  void _select(String g) => _filter({'g': g == _all ? null : g, 'page': '1'});

  @override
  Widget build(BuildContext context) {
    final status = _query['status'] ?? '', sort = _query['sort'] ?? 'updated';
    final list = [
      for (final m in _mangas)
        if ((_genre == _all ||
                m.genreList.any(
                  (g) => g.toLowerCase() == _genre.toLowerCase(),
                )) &&
            (status.isEmpty || m.status == status))
          m,
    ];
    if (sort == 'title') {
      list.sort((a, b) => sortKey(a.title).compareTo(sortKey(b.title)));
    }
    if (sort == 'chapter') {
      num last(Manga m) => m.latestChapter?.number ?? 0;
      list.sort((a, b) => last(b).compareTo(last(a)));
    }
    final pages = _pageCount(list.length);
    final page = _pageOf(widget.uri).clamp(1, pages < 1 ? 1 : pages);
    return AppPage(
      slivers: [
        _box(
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 24,
                          decoration: BoxDecoration(
                            color: C.sakura,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Txt(
                            context.tr('Thể loại truyện'),
                            size: 24,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Txt(
                      context.tr(
                        'Khám phá các bộ truyện tranh theo thể loại yêu thích của bạn',
                      ),
                      size: context.phone ? 12 : 14,
                      color: C.g400,
                    ),
                  ],
                ),
              ),
              if (!_loading)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: C.white(.05),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Txt(
                    '${list.length} ${context.tr('truyện')}',
                    size: 12,
                    color: C.g400,
                  ),
                ),
            ],
          ),
        ),
        _box(
          Padding(
            padding: const EdgeInsets.only(top: 24, bottom: 32),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in [_all, ..._genres]) _chip(context, g),
              ],
            ),
          ),
        ),
        _box(
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                _labeled(
                  context,
                  'Trạng thái',
                  AppSelect(
                    value: status,
                    label: context.tr('Trạng thái'),
                    items: {
                      '': context.tr(_all),
                      for (final s in {for (final m in _mangas) m.status})
                        if (s.isNotEmpty) s: context.tr(s),
                    },
                    onChanged: (v) => _filter({'status': v, 'page': '1'}),
                  ),
                ),
                _labeled(
                  context,
                  'Sắp xếp',
                  AppSelect(
                    value: sort,
                    label: context.tr('Sắp xếp'),
                    items: {
                      'updated': context.tr('Mới cập nhật'),
                      'title': context.tr('Tên truyện'),
                      'chapter': context.tr('Số chương'),
                    },
                    onChanged: (v) => _filter({'sort': v, 'page': '1'}),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_error.isNotEmpty) _box(Txt(context.tr(_error))),
        if (_loading)
          _box(const Loader())
        else if (list.isEmpty)
          _box(
            EmptyState(
              title:
                  '${context.tr('Chưa có truyện nào thuộc thể loại "')}$_genre"',
              hint: context.tr('Hãy chọn thể loại khác để khám phá thêm.'),
              action: context.tr('Xem tất cả thể loại'),
              onAction: () => _select(_all),
            ),
          )
        else
          MangaGrid(_slice(list, page)),
        if (pages > 1)
          _box(
            Pager(
              page: page,
              pages: pages,
              onPage: (p) => _filter({'page': '$p'}),
            ),
          ),
      ],
    );
  }

  Widget _labeled(BuildContext context, String label, Widget child) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [Txt(context.tr(label)), child],
  );

  Widget _chip(BuildContext context, String g) {
    final active = g == _genre;
    return Semantics(
      selected: active,
      child: TextButton(
        onPressed: () => _select(g),
        style: TextButton.styleFrom(
          backgroundColor: active ? C.sakura : C.white(.05),
          foregroundColor: active ? Colors.white : C.g300,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: TextStyle(
            fontFamily: 'Poppins',
            fontFamilyFallback: fontFallback,
            fontWeight: FontWeight.w500,
            fontSize: context.phone ? 12 : 14,
          ),
        ),
        child: Text(context.tr(g)),
      ),
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage(this.uri, {super.key});
  final Uri uri;
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _draft = TextEditingController();
  String _query = '', _error = '';
  List<Manga> _results = [];
  bool _loading = false;

  static String _read(Uri uri) =>
      (uri.queryParameters['q'] ?? uri.queryParameters['query'] ?? '').trim();

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void didUpdateWidget(SearchPage old) {
    super.didUpdateWidget(old);
    if (_read(old.uri) != _read(widget.uri)) _run();
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final query = _query = _draft.text = _read(widget.uri);
    _error = '';
    _results = [];
    _loading = query.isNotEmpty;
    if (query.isEmpty) return;
    var found = <Manga>[];
    var error = '';
    try {
      found = await app.manga.search(query);
    } on ApiException {
      error = 'Không tải được kết quả. Vui lòng thử lại.';
    }
    if (!mounted || query != _query) return;
    setState(() {
      _results = found;
      _error = error;
      _loading = false;
    });
  }

  void _go(String q, [int page = 1]) => context.go(
    Uri(
      path: '/search',
      queryParameters: {'q': q, if (page > 1) 'page': '$page'},
    ).toString(),
  );

  @override
  Widget build(BuildContext context) {
    final pages = _pageCount(_results.length);
    final page = _pageOf(widget.uri).clamp(1, pages < 1 ? 1 : pages);
    return AppPage(
      slivers: [
        _box(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt(
                context.tr('Kết quả tìm kiếm'),
                size: 24,
                weight: FontWeight.w700,
              ),
              const SizedBox(height: 16),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _draft,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (v) => _go(v.trim()),
                      decoration: inputBox(
                        hint: context.tr('Tên truyện hoặc tác giả'),
                        fill: C.card,
                        radius: 30,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  PillButton(
                    context.tr('Tìm kiếm'),
                    onPressed: () => _go(_draft.text.trim()),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_error.isNotEmpty) Txt(context.tr(_error)),
              if (_query.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Text.rich(
                    TextSpan(
                      style: const TextStyle(fontSize: 14, color: C.g400),
                      children: [
                        TextSpan(text: '${context.tr('Từ khóa:')} '),
                        TextSpan(
                          text: '"$_query"',
                          style: const TextStyle(
                            color: C.sakura,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        TextSpan(
                          text:
                              ' (${_results.length} ${context.tr('kết quả)')}',
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_loading)
          _box(const Loader())
        else if (_query.isNotEmpty && _error.isEmpty && _results.isEmpty)
          _box(
            EmptyState(
              title: context.tr('Không tìm thấy truyện phù hợp'),
              hint: context.tr(
                'Thử tìm kiếm với tên truyện khác hoặc tên tác giả.',
              ),
            ),
          )
        else if (_results.isNotEmpty)
          MangaGrid(_slice(_results, page)),
        if (pages > 1)
          _box(Pager(page: page, pages: pages, onPage: (p) => _go(_query, p))),
        if (_query.isEmpty) _box(const TrendingSection()),
      ],
    );
  }
}

class TrendingPage extends StatelessWidget {
  const TrendingPage({super.key});
  @override
  Widget build(BuildContext context) =>
      AppPage(slivers: [_box(const TrendingSection())]);
}

/// Bảng xếp hạng; dùng ở trang Thịnh hành và trang tìm kiếm khi chưa nhập từ khóa.
class TrendingSection extends StatefulWidget {
  const TrendingSection({super.key});
  @override
  State<TrendingSection> createState() => _TrendingSectionState();
}

class _TrendingSectionState extends State<TrendingSection> {
  static const _periods = {
    'day': 'Hôm nay',
    'week': 'Tuần',
    'month': 'Tháng',
    'all': 'Tất cả',
  };
  String _period = 'week', _error = '';
  bool _loading = true;
  List<({Manga manga, int views})> _rows = [];

  @override
  void initState() {
    super.initState();
    _load('week');
  }

  Future<void> _load(String period) async {
    setState(() {
      _period = period;
      _loading = true;
      _error = '';
    });
    try {
      final rows = await app.manga.trending(period);
      if (_period != period) return;
      _rows = rows;
    } on ApiException {
      if (_period != period) return;
      _error = 'Không tải được xếp hạng';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final phone = context.phone;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          spacing: 10,
          children: [
            Image.asset('assets/images/trending_fire_1.png', width: 36),
            Flexible(
              child: Txt(
                context.tr('Thịnh hành'),
                size: phone ? 26 : 32,
                italic: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          children: [
            for (final p in _periods.entries)
              LinkButton(
                context.tr(p.value),
                size: 14,
                color: p.key == _period ? C.sakura : null,
                onPressed: () => _load(p.key),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            vertical: phone ? 16 : 24,
            horizontal: phone ? 0 : 24,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [C.pink(.06), C.pink(0)],
            ),
          ),
          child: Column(
            children: [
              Txt(context.tr('Truyện nổi bật'), color: C.sakura2),
              const SizedBox(height: 12),
              Txt(
                context.tr(
                  'Xếp hạng theo lượt đọc chương, mỗi người được tính một lần/chương/ngày.',
                ),
                size: 12,
                color: C.g400,
                align: TextAlign.center,
              ),
              const SizedBox(height: 24),
              if (_error.isNotEmpty) Txt(context.tr(_error)),
              if (_loading)
                PageState.loading('Đang tải truyện…', factor: .3)
              else if (_rows.isEmpty)
                PageState(
                  factor: .3,
                  children: [
                    Txt(
                      context.tr(
                        'Chưa có lượt đọc trong khoảng thời gian này.',
                      ),
                      color: C.muted,
                      align: TextAlign.center,
                    ),
                  ],
                )
              else
                for (var i = 0; i < _rows.length; i += phone ? 1 : 2)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 28),
                    child: phone
                        ? _row(context, _rows[i])
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 28,
                            children: [
                              Expanded(child: _row(context, _rows[i])),
                              Expanded(
                                child: i + 1 < _rows.length
                                    ? _row(context, _rows[i + 1])
                                    : const SizedBox(),
                              ),
                            ],
                          ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, ({Manga manga, int views}) row) {
    final m = row.manga;
    return InkWell(
      onTap: () => context.open('/comic/${m.id}'),
      borderRadius: BorderRadius.circular(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: NetImage(m.cover, width: 120, height: 156),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Txt(m.title, size: 18),
                Txt(
                  '${row.views} ${context.tr('lượt đọc')}',
                  size: 12,
                  color: C.muted,
                ),
                Txt(m.author, size: 12, color: C.muted),
                Txt(m.status, size: 12, color: C.muted),
                Txt(m.description, size: 12, color: C.muted, lines: 2),
                Txt(m.genres, size: 12, color: C.sakura),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
