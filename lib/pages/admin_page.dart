import 'dart:async';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/nav.dart';
import '../core/platform.dart';
import '../core/theme.dart';
import '../models.dart';
import '../services/services.dart';
import '../widgets/app_page.dart';
import '../widgets/common.dart';
import '../widgets/net_image.dart';
import 'admin_models.dart';

/// Trang quản trị nội dung. Giữ tiếng Việt như bản web.
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  static AdminPageState? _active;

  /// Hỏi lại trước khi rời trang nếu còn thay đổi chưa lưu.
  static Future<bool> canLeave() async {
    final s = _active;
    if (s == null || !s.mounted) return true;
    if (s._busy) return false;
    if (!s.hasUnsavedChanges) return true;
    return s._confirm(
      'Có thay đổi chưa lưu',
      'Bạn có thay đổi chưa lưu. Rời trang và bỏ các thay đổi này?',
    );
  }

  @override
  State<AdminPage> createState() => AdminPageState();
}

class AdminPageState extends State<AdminPage> {
  String _tab = 'overview', _error = '', _message = '', _state = 'all';
  bool _busy = false;
  Json? _dashboard;
  List<CmsManga> _rows = [];
  List<Json> _list = [];
  final _roleDraft = <String, String>{};
  int _total = 0, _pages = 0, _page = 1;

  CmsManga? _manga;
  CmsChapter? _chapter;
  List<CmsPageImage> _images = [];
  String _status = 'Đang tiến hành', _cover = '';

  final _q = TextEditingController(), _newTitle = TextEditingController();
  final _title = TextEditingController(), _author = TextEditingController();
  final _genres = TextEditingController(), _about = TextEditingController();
  final _chapterTitle = TextEditingController();
  final _chapterNumber = TextEditingController();
  final _newChapterTitle = TextEditingController();
  final _newChapterNumber = TextEditingController(text: '1');
  late final VoidCallback _removeGuard;

  List<TextEditingController> get _controllers => [
    _q,
    _newTitle,
    _title,
    _author,
    _genres,
    _about,
    _chapterTitle,
    _chapterNumber,
    _newChapterTitle,
    _newChapterNumber,
  ];

  @override
  void initState() {
    super.initState();
    AdminPage._active = this;
    _removeGuard = guardUnload(() => _busy || hasUnsavedChanges);
    _run(_load);
  }

  @override
  void dispose() {
    if (AdminPage._active == this) AdminPage._active = null;
    _removeGuard();
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  // ----- Dữ liệu -----

  Future<dynamic> _get(String path) => app.api.get('/admin$path', auth: true);
  Future<dynamic> _post(String path, Json body) =>
      app.api.post('/admin$path', body, auth: true);
  Future<dynamic> _put(String path, Json body) =>
      app.api.put('/admin$path', body);

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = '';
      _message = '';
    });
    try {
      await action();
    } on ApiException catch (e) {
      _error = e.message ?? 'Không thể thực hiện. Vui lòng thử lại.';
    } finally {
      _busy = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _load() async {
    if (_tab == 'overview') {
      _dashboard = ((await _get('/dashboard')) as Map).cast();
      return;
    }
    final path = _tab == 'catalog' ? '/mangas' : '/$_tab';
    final query = Uri(
      queryParameters: {
        'page': '$_page',
        'q': _q.text,
        if (_tab == 'catalog') 'state': _state,
      },
    ).query;
    final r = await _get('$path?$query');
    final data = jsonList(r['data']);
    if (_tab == 'catalog') {
      _rows = data.map(CmsManga.fromJson).toList();
    } else {
      _list = data;
      _roleDraft.clear();
    }
    _total = r['total'] as int;
    _pages = r['pages'] as int;
  }

  num? _number(TextEditingController c) =>
      num.tryParse(c.text.trim().replaceAll(',', '.'));

  bool get hasUnsavedChanges {
    final m = _manga, c = _chapter;
    if (m == null) return false;
    return _title.text != m.title ||
        _author.text != m.author ||
        _genres.text != m.genres ||
        _about.text != m.description ||
        _status != m.status ||
        _cover != m.cover ||
        (c != null &&
            (_chapterTitle.text != c.title ||
                _number(_chapterNumber) != c.number ||
                !listEquals(
                  [for (final i in _images) i.url],
                  [for (final i in c.images) i.url],
                )));
  }

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: C.card,
          title: Txt(title, size: 18, weight: FontWeight.w500),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Txt(body, size: 13, color: C.g300, height: 1.8),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Xác nhận'),
            ),
          ],
        ),
      ) ??
      false;

  /// Chỉ chạy [action] khi không còn thay đổi dở dang hoặc người dùng đồng ý bỏ.
  Future<void> _switch(Future<void> Function() action) async {
    if (_busy) return;
    if (hasUnsavedChanges &&
        !await _confirm(
          'Có thay đổi chưa lưu',
          'Bỏ thay đổi chưa lưu và tiếp tục? Nội dung đã lưu trên server sẽ được giữ nguyên.',
        )) {
      return;
    }
    if (mounted) await _run(action);
  }

  void _switchTab(String tab) => _switch(() async {
    _tab = tab;
    _q.clear();
    _page = 1;
    _list = [];
    _manga = null;
    _chapter = null;
    await _load();
  });

  void _search() => _run(() async {
    _page = 1;
    await _load();
  });

  void _fillManga(CmsManga m) {
    _manga = m;
    _title.text = m.title;
    _author.text = m.author;
    _genres.text = m.genres;
    _about.text = m.description;
    _status = m.status;
    _cover = m.cover;
  }

  void _fillChapter(CmsChapter c) {
    _chapter = c;
    _images = [...c.images];
    _chapterTitle.text = c.title;
    _chapterNumber.text = formatNumber(c.number);
  }

  void _openManga(String id) => _switch(() async {
    final m = CmsManga.fromJson(await _get('/mangas/$id'));
    _fillManga(m);
    _chapter = null;
    _newChapterNumber.text = formatNumber(
      m.chapters.fold<num>(0, (n, c) => max(n, c.number)) + 1,
    );
  });

  void _createManga() {
    if (_newTitle.text.trim().isEmpty) return;
    _switch(() async {
      _fillManga(
        CmsManga.fromJson(await _post('/mangas', {'title': _newTitle.text})),
      );
      _newTitle.clear();
      _newChapterNumber.text = '1';
      _chapter = null;
      await _load();
      _message =
          'Đã tạo truyện nháp. Thêm ảnh bìa và chương trước khi xuất bản.';
    });
  }

  void _saveManga([Json extra = const {}]) => _run(() async {
    final m = _manga!;
    _fillManga(
      CmsManga.fromJson(
        await _put('/mangas/${m.id}', {
          'title': _title.text,
          'author': _author.text,
          'description': _about.text,
          'genres': _genres.text,
          'status': _status,
          if (_cover.isNotEmpty) 'cover_image_url': _cover,
          'version': m.version,
          ...extra,
        }),
      ),
    );
    await _load();
    _message = 'Đã lưu truyện.';
  });

  Future<List<PlatformFile>> _pick(bool multiple) async {
    // Android không nhận bộ lọc avif nên dùng trình chọn ảnh của hệ thống.
    const extensions = ['jpg', 'jpeg', 'png', 'webp', 'gif', 'avif'];
    final type = kIsWeb ? FileType.custom : FileType.image;
    final allowed = kIsWeb ? extensions : null;
    if (multiple) {
      return FilePicker.pickFiles(type: type, allowedExtensions: allowed);
    }
    final file = await FilePicker.pickFile(
      type: type,
      allowedExtensions: allowed,
    );
    return [?file];
  }

  Future<List<String>> _upload(List<PlatformFile> files) async {
    final r = await app.api.upload('/admin/media', [
      for (final f in files) (name: f.name, bytes: await f.readAsBytes()),
    ]);
    return [for (final d in jsonList(r['data'])) d['url'] as String];
  }

  Future<void> _uploadCover() async {
    final files = await _pick(false);
    if (files.isEmpty || !mounted) return;
    await _run(() async {
      _cover = (await _upload(files)).first;
      _message = 'Ảnh bìa đã tải lên. Bấm Lưu thay đổi để gắn vào truyện.';
    });
  }

  Future<void> _uploadPages() async {
    final files = await _pick(true);
    if (files.isEmpty || !mounted) return;
    files.sort((a, b) => compareNatural(a.name, b.name));
    await _run(() async {
      for (var i = 0; i < files.length; i += 10) {
        final end = min(i + 10, files.length);
        if (mounted) {
          setState(
            () => _message = 'Đang tải ảnh ${i + 1}–$end / ${files.length}',
          );
        }
        final urls = await _upload(files.sublist(i, end));
        _images = [..._images, for (final u in urls) CmsPageImage(u)];
      }
      _message =
          'Đã tải ${files.length} ảnh lên server. Bấm Lưu chương để gắn các trang.';
    });
  }

  Future<void> _reloadManga() async {
    _manga = CmsManga.fromJson(await _get('/mangas/${_manga!.id}'));
    await _load();
  }

  void _createChapter() {
    if (_newChapterTitle.text.trim().isEmpty) return;
    final number = _number(_newChapterNumber);
    if (number == null) {
      return setState(() => _error = 'Số chương không hợp lệ.');
    }
    _switch(() async {
      final c = CmsChapter.fromJson(
        await _post('/mangas/${_manga!.id}/chapters', {
          'title': _newChapterTitle.text,
          'chapter_number': number,
        }),
      );
      _fillChapter(c);
      _newChapterTitle.clear();
      _newChapterNumber.text = formatNumber(number + 1);
      final fresh = CmsManga.fromJson(await _get('/mangas/${_manga!.id}'));
      _fillManga(fresh);
      await _load();
      _message = 'Đã tạo chương nháp. Tải ảnh và lưu trước khi xuất bản.';
    });
  }

  void _openChapter(String id) => _switch(() async {
    _fillManga(_manga!);
    _fillChapter(CmsChapter.fromJson(await _get('/chapters/$id')));
  });

  void _saveChapter([Json extra = const {}]) {
    final number = _number(_chapterNumber);
    if (number == null) {
      return setState(() => _error = 'Số chương không hợp lệ.');
    }
    _run(() async {
      final c = _chapter!;
      _fillChapter(
        CmsChapter.fromJson(
          await _put('/chapters/${c.id}', {
            'title': _chapterTitle.text.isEmpty ? c.title : _chapterTitle.text,
            'chapter_number': number,
            'images': [for (final i in _images) i.toJson()],
            'version': c.version,
            ...extra,
          }),
        ),
      );
      await _reloadManga();
      _message = 'Đã lưu chương và thứ tự trang.';
    });
  }

  Future<void> _archive(bool chapter) async {
    if (!await _confirm(
      'Đưa vào thùng rác?',
      'Nội dung sẽ được ẩn khỏi độc giả. Bạn có thể khôi phục trong trang quản trị.',
    )) {
      return;
    }
    chapter ? _saveChapter({'archived': true}) : _saveManga({'archived': true});
  }

  void _movePage(int i, int delta) => setState(() {
    final next = [..._images];
    final item = next.removeAt(i);
    next.insert(i + delta, item);
    _images = next;
  });

  void _moderate(Json c) => _run(() async {
    await _put('/comments/${c['id']}', {'hidden': c['hidden'] != true});
    await _load();
    _message = 'Đã cập nhật kiểm duyệt bình luận.';
  });

  Future<void> _applyRole(Json user, String role) async {
    if (!await _confirm(
      'Thay đổi quyền tài khoản?',
      '${user['email']} → ${roles[role]}',
    )) {
      return;
    }
    await _run(() async {
      await _put('/users/${user['id']}/role', {'role': role});
      await _load();
      _message = 'Đã cập nhật quyền tài khoản.';
    });
  }

  // ----- Giao diện -----

  bool get _narrow => context.screenWidth <= 700;

  Widget _button(
    String label,
    VoidCallback? onPressed, {
    bool primary = false,
    bool danger = false,
    bool active = false,
    double size = 13,
  }) => TextButton(
    onPressed: _busy ? null : onPressed,
    style: TextButton.styleFrom(
      backgroundColor: primary || active ? C.sakura : C.white(.04),
      disabledBackgroundColor: primary || active ? C.pink(.4) : C.white(.02),
      foregroundColor: primary || active
          ? C.onSakura
          : danger
          ? C.danger
          : Colors.white,
      padding: EdgeInsets.symmetric(horizontal: _narrow ? 12 : 15),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: C.white(.07)),
      ),
      textStyle: TextStyle(
        fontFamily: 'Poppins',
        fontFamilyFallback: fontFallback,
        fontSize: size,
      ),
    ),
    child: Text(label),
  );

  Widget _panel(Widget child, {double? padding}) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(padding ?? (context.compact ? 18 : 24)),
    decoration: BoxDecoration(
      color: C.card,
      border: Border.all(color: C.white(.045)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );

  Widget _input(
    TextEditingController controller, {
    String? hint,
    String? label,
    int lines = 1,
    int? maxLength,
    bool number = false,
    VoidCallback? onSubmit,
  }) {
    final field = Semantics(
      label: label ?? hint,
      child: TextField(
        controller: controller,
        enabled: !_busy,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 5,
        maxLength: maxLength,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : null,
        onSubmitted: onSubmit == null ? null : (_) => onSubmit(),
        style: const TextStyle(fontSize: 14),
        decoration: inputBox(hint: hint, radius: 9),
      ),
    );
    if (label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 7,
      children: [
        ExcludeSemantics(child: Txt(label, size: 12, color: C.g300)),
        field,
      ],
    );
  }

  Widget _badge(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: C.pink(.08),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Txt(text, size: 10, color: C.sakura),
  );

  Widget _heading(String title, [String? badge]) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      children: [
        Expanded(child: Txt(title, size: 18, weight: FontWeight.w500)),
        if (badge != null) _badge(badge),
      ],
    ),
  );

  Widget _empty(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 12),
    child: Txt(text, size: 12, color: C.g400),
  );

  /// Hai cột trên màn hình rộng, một cột trên điện thoại.
  Widget _pair(Widget a, Widget b) => _narrow
      ? Column(spacing: 18, children: [a, b])
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 18,
          children: [
            Expanded(child: a),
            Expanded(child: b),
          ],
        );

  @override
  Widget build(BuildContext context) {
    final admin = app.auth.user?.role == 'admin';
    Widget tab(String id, String label) => _button(
      label,
      () => _switchTab(id),
      active: _tab == id,
      size: _narrow ? 11 : 13,
    );
    Widget notice(String text, {bool error = false}) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: C.pink(.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: error ? C.danger.withValues(alpha: .38) : C.pink(.19),
        ),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Semantics(
            liveRegion: true,
            child: Txt(text, size: 13, color: error ? C.danger : C.sakura2),
          ),
          if (error && _manga != null)
            _button('Tải lại dữ liệu', () => _openManga(_manga!.id)),
        ],
      ),
    );
    return AppPage(
      maxWidth: 1440,
      padding: _narrow
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 20)
          : context.compact
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 24)
          : const EdgeInsets.all(32),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'RAIKU • QUẢN TRỊ',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 2,
                            color: C.sakura,
                          ),
                        ),
                        Txt(
                          'Thư viện của bạn',
                          size: _narrow ? 24 : 30,
                          weight: FontWeight.w600,
                        ),
                        const Txt(
                          'Quản lý truyện và ảnh trên server',
                          color: C.g400,
                        ),
                      ],
                    ),
                  ),
                  LinkButton(
                    'Xem website ↗',
                    color: C.sakura,
                    size: _narrow ? 11 : 14,
                    onPressed: () => context.go('/'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  tab('overview', 'Tổng quan'),
                  tab('catalog', 'Truyện & chương'),
                  tab('comments', 'Bình luận'),
                  if (admin) tab('users', 'Tài khoản'),
                  if (admin) tab('audit', 'Nhật ký'),
                ],
              ),
              const SizedBox(height: 24),
              if (_error.isNotEmpty) notice(_error, error: true),
              if (_message.isNotEmpty) notice(_message),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Txt('Đang xử lý…', size: 12, color: C.sakura),
                ),
              if (_tab == 'overview') ..._overview() else _filters(),
              if (_tab == 'catalog') _catalog(),
              if (_tab == 'users') _users(),
              if (_tab == 'comments') _comments(),
              if (_tab == 'audit') _audit(),
              if (_tab != 'overview' && _pages > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 20,
                    children: [
                      _button(
                        '← Trước',
                        _page <= 1 ? null : () => _goPage(_page - 1),
                      ),
                      Txt('$_page / $_pages', size: 12),
                      _button(
                        'Sau →',
                        _page >= _pages ? null : () => _goPage(_page + 1),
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

  void _goPage(int page) => _run(() async {
    _page = page;
    await _load();
  });

  List<Widget> _overview() {
    final d = _dashboard;
    if (d == null) return [];
    Widget stat(String label, Object? value, String note) => _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt(label, color: C.g300),
          Txt('$value', size: _narrow ? 30 : 38, weight: FontWeight.w500),
          Txt(note, size: 13, color: C.g400),
        ],
      ),
    );
    final stats = [
      stat('Truyện', d['mangas'], '${d['published']} đã xuất bản'),
      stat('Chương', d['chapters'], 'Trong thư viện'),
      stat('Độc giả', d['users'], 'Tài khoản đăng ký'),
      stat(
        'Ảnh trên server',
        d['media'],
        '${megabytes(d['media_bytes'] as num)} MB',
      ),
    ];
    final columns = context.compact ? 2 : 4;
    return [
      for (var i = 0; i < stats.length; i += columns)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            spacing: 16,
            children: [
              for (final s in stats.skip(i).take(columns)) Expanded(child: s),
            ],
          ),
        ),
      const SizedBox(height: 8),
      _panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _heading('Xuất bản một bộ truyện'),
            for (final step in const [
              '1. Tạo truyện nháp và điền thông tin.',
              '2. Tải ảnh bìa, tạo chương và tải ảnh các trang.',
              '3. Kiểm tra thứ tự trang, xuất bản chương rồi xuất bản truyện.',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Txt(step, color: C.g300),
              ),
            const SizedBox(height: 10),
            _button(
              'Quản lý truyện →',
              () => _switchTab('catalog'),
              primary: true,
            ),
          ],
        ),
      ),
    ];
  }

  Widget _filters() => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: _narrow ? double.infinity : 220,
          child: _input(_q, hint: 'Tìm kiếm…', onSubmit: _search),
        ),
        if (_tab == 'catalog')
          AppSelect(
            value: _state,
            label: 'Lọc trạng thái',
            size: 14,
            color: C.page,
            border: true,
            items: const {
              'all': 'Tất cả đang dùng',
              'published': 'Đã xuất bản',
              'draft': 'Bản nháp',
              'archived': 'Thùng rác',
            },
            onChanged: _busy ? null : (String v) => setState(() => _state = v),
          ),
        _button('Tìm kiếm', _search),
        Txt('$_total mục', size: 12, color: C.g400),
      ],
    ),
  );

  Widget _catalog() {
    final list = _panel(
      padding: 8,
      ConstrainedBox(
        constraints: BoxConstraints(maxHeight: _narrow ? 270 : 9999),
        child: SingleChildScrollView(
          primary: false,
          child: Column(
            children: [
              for (final row in _rows) _catalogRow(row),
              if (_rows.isEmpty && !_busy)
                _empty('Chưa có truyện trong danh sách này.'),
            ],
          ),
        ),
      ),
    );
    final editor = _manga == null
        ? _panel(
            const SizedBox(
              height: 190,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [
                  Txt('Chọn một truyện để biên tập', size: 18),
                  Txt('Hoặc thêm truyện mới để bắt đầu xây dựng thư viện.'),
                ],
              ),
            ),
          )
        : Column(
            spacing: 20,
            children: [
              _mangaPanel(_manga!),
              _chaptersPanel(_manga!),
              if (_chapter != null) _chapterPanel(_chapter!),
            ],
          );
    return Column(
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: _input(
                _newTitle,
                hint: 'Tên truyện mới',
                maxLength: 255,
                onSubmit: _createManga,
              ),
            ),
            ValueListenableBuilder(
              valueListenable: _newTitle,
              builder: (_, value, _) => _button(
                '+ Thêm truyện',
                value.text.trim().isEmpty ? null : _createManga,
                primary: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (_narrow)
          Column(spacing: 24, children: [list, editor])
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 24,
            children: [
              SizedBox(width: context.compact ? 240 : 310, child: list),
              Expanded(child: editor),
            ],
          ),
      ],
    );
  }

  BoxDecoration _rowBox(bool selected) => BoxDecoration(
    color: selected ? C.pink(.06) : C.white(.04),
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: selected ? C.pink(.44) : C.white(.05)),
  );

  Widget _catalogRow(CmsManga row) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: InkWell(
      onTap: _busy ? null : () => _openManga(row.id),
      borderRadius: BorderRadius.circular(10),
      child: Ink(
        padding: const EdgeInsets.all(10),
        decoration: _rowBox(_manga?.id == row.id),
        child: Row(
          spacing: 12,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: NetImage(row.cover, width: 42, height: 62),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt(row.title, size: 13, weight: FontWeight.w700, lines: 2),
                  Txt(
                    '${row.chapterCount} chương · ${row.state}',
                    size: 10,
                    color: C.g400,
                  ),
                ],
              ),
            ),
            const Txt('›'),
          ],
        ),
      ),
    ),
  );

  Widget _mangaPanel(CmsManga m) {
    const statuses = ['Đang tiến hành', 'Hoàn thành', 'Tạm ngưng'];
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading('Thông tin truyện', m.state),
          Row(
            spacing: _narrow ? 12 : 20,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: NetImage(
                  _cover,
                  width: 90,
                  height: 130,
                  label: 'Ảnh bìa',
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    _button('Tải ảnh bìa', _uploadCover),
                    const Txt(
                      'Ảnh được lưu trên server. JPEG, PNG, WebP, GIF, AVIF; tối đa 20 MB/ảnh.',
                      size: 11,
                      height: 1.7,
                      color: C.g400,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _pair(
            _input(_title, label: 'Tên truyện', maxLength: 255),
            _input(_author, label: 'Tác giả', maxLength: 100),
          ),
          const SizedBox(height: 18),
          _pair(
            _input(
              _genres,
              label: 'Thể loại',
              hint: 'Hành Động, Phiêu Lưu…',
              maxLength: 255,
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                const Txt('Trạng thái', size: 12, color: C.g300),
                AppSelect(
                  value: _status,
                  label: 'Trạng thái',
                  size: 14,
                  color: C.page,
                  border: true,
                  expanded: true,
                  items: {
                    for (final s in {...statuses, _status}) s: s,
                  },
                  onChanged: _busy
                      ? null
                      : (String v) => setState(() => _status = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _input(_about, label: 'Mô tả', lines: 5, maxLength: 100000),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _button('Lưu thay đổi', _saveManga, primary: true),
              if (!m.archived)
                _button(
                  m.published ? 'Chuyển về nháp' : 'Xuất bản truyện',
                  () => _saveManga({'published': !m.published}),
                ),
              if (m.archived)
                _button(
                  'Khôi phục truyện',
                  () => _saveManga({'archived': false}),
                ),
              if (!m.archived)
                _button(
                  'Đưa vào thùng rác',
                  () => _archive(false),
                  danger: true,
                ),
              if (m.published && !m.archived)
                LinkButton(
                  'Xem truyện ↗',
                  color: C.sakura,
                  size: 12,
                  onPressed: () => context.open('/comic/${m.id}'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chaptersPanel(CmsManga m) {
    final number = SizedBox(
      width: 90,
      child: _input(_newChapterNumber, label: 'Số chương', number: true),
    );
    final title = Expanded(
      child: _input(
        _newChapterTitle,
        label: 'Tên chương',
        maxLength: 255,
        onSubmit: _createChapter,
      ),
    );
    final add = ValueListenableBuilder(
      valueListenable: _newChapterTitle,
      builder: (_, value, _) => _button(
        '+ Thêm chương',
        value.text.trim().isEmpty ? null : _createChapter,
      ),
    );
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading('Danh sách chương'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 12,
            children: [number, title, if (!context.compact) add],
          ),
          if (context.compact)
            Padding(padding: const EdgeInsets.only(top: 12), child: add),
          const SizedBox(height: 18),
          for (final c in m.chapters)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: InkWell(
                onTap: _busy ? null : () => _openChapter(c.id),
                borderRadius: BorderRadius.circular(10),
                child: Ink(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 10,
                  ),
                  decoration: _rowBox(_chapter?.id == c.id),
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Txt(
                          '${formatNumber(c.number)} · ${c.title}',
                          size: 13,
                        ),
                      ),
                      Txt(
                        '${c.pageCount} trang · ${c.state}',
                        size: 10,
                        color: C.g400,
                      ),
                      if (!_narrow) const Txt('Chỉnh sửa ›', size: 10),
                    ],
                  ),
                ),
              ),
            ),
          if (m.chapters.isEmpty) _empty('Chưa có chương.'),
        ],
      ),
    );
  }

  Widget _chapterPanel(CmsChapter c) => _panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading('Biên tập chương ${formatNumber(c.number)}', c.state),
        _pair(
          _input(_chapterNumber, label: 'Số chương', number: true),
          _input(_chapterTitle, label: 'Tên chương', maxLength: 255),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _button('+ Tải ảnh các trang', _uploadPages),
            Txt('${_images.length} trang', size: 12),
          ],
        ),
        const SizedBox(height: 12),
        const Txt(
          'Ảnh mới được xếp theo tên file (1, 2, 10…). Dùng mũi tên để đổi thứ tự; bấm Lưu chương để áp dụng.',
          size: 11,
          height: 1.7,
          color: C.g400,
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, box) {
            final columns = max(1, (box.maxWidth + 14) ~/ 144);
            final width = (box.maxWidth - 14 * (columns - 1)) / columns;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (var i = 0; i < _images.length; i++) _pageCard(i, width),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _button('Lưu chương', _saveChapter, primary: true),
            if (!c.archived)
              _button(
                c.published ? 'Chuyển chương về nháp' : 'Xuất bản chương',
                () => _saveChapter({'published': !c.published}),
              ),
            if (c.archived)
              _button(
                'Khôi phục chương',
                () => _saveChapter({'archived': false}),
              ),
            if (!c.archived)
              _button(
                'Đưa chương vào thùng rác',
                () => _archive(true),
                danger: true,
              ),
          ],
        ),
      ],
    ),
  );

  Widget _pageCard(int i, double width) {
    Widget icon(
      IconData data,
      String tip,
      VoidCallback? onPressed, [
      Color? color,
    ]) => IconButton(
      tooltip: tip,
      onPressed: _busy ? null : onPressed,
      icon: Icon(data, size: 16),
      color: color,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 30, minHeight: 32),
    );
    return Container(
      width: width,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: C.white(.07)),
      ),
      child: Column(
        children: [
          Container(
            color: C.page,
            height: 190,
            width: width,
            child: NetImage(
              _images[i].url,
              fit: BoxFit.contain,
              width: width,
              height: 190,
              label: 'Trang ${i + 1}',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7),
            child: Row(
              children: [
                Expanded(
                  child: Txt('${i + 1}', size: 12, weight: FontWeight.w700),
                ),
                icon(
                  Icons.arrow_back,
                  'Đưa trang ${i + 1} lên trước',
                  i == 0 ? null : () => _movePage(i, -1),
                ),
                icon(
                  Icons.arrow_forward,
                  'Đưa trang ${i + 1} ra sau',
                  i == _images.length - 1 ? null : () => _movePage(i, 1),
                ),
                icon(
                  Icons.close,
                  'Bỏ trang ${i + 1}',
                  () => setState(() => _images = [..._images]..removeAt(i)),
                  C.danger,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _table(List<String> headers, List<List<Widget>> rows) => _panel(
    LayoutBuilder(
      builder: (context, box) => DragScroll(
        child: SingleChildScrollView(
          primary: false,
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: DataTable(
              horizontalMargin: 12,
              columnSpacing: 24,
              dataRowMinHeight: 56,
              dataRowMaxHeight: 64,
              dividerThickness: .5,
              headingTextStyle: const TextStyle(
                fontFamily: 'Poppins',
                fontFamilyFallback: fontFallback,
                fontSize: 12,
                color: C.g400,
              ),
              columns: [for (final h in headers) DataColumn(label: Text(h))],
              rows: [
                for (final r in rows)
                  DataRow(cells: [for (final w in r) DataCell(w)]),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _users() => _table(
    ['Độc giả', 'Vai trò', 'Phân quyền'],
    [for (final u in _list) _userRow(u)],
  );

  List<Widget> _userRow(Json u) {
    final id = u['id'] as String, role = u['role'] as String;
    final name = u['name'] as String? ?? '';
    final self = id == app.auth.user?.id;
    final draft = _roleDraft[id] ?? role;
    return [
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt(
            name.isEmpty ? 'Độc giả' : name,
            size: 12,
            weight: FontWeight.w700,
          ),
          Txt('${u['email']}', size: 11, color: C.g400),
        ],
      ),
      Txt(roles[role] ?? role, size: 12),
      Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          AppSelect(
            value: draft,
            label: 'Vai trò tài khoản',
            size: 12,
            color: C.page,
            border: true,
            items: roles,
            onChanged: _busy || self
                ? null
                : (String v) => setState(() => _roleDraft[id] = v),
          ),
          _button('Áp dụng', self ? null : () => _applyRole(u, draft)),
        ],
      ),
    ];
  }

  Widget _comments() => Column(
    spacing: 16,
    children: [
      for (final c in _list)
        _panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Txt('${c['manga_title']}', weight: FontWeight.w700),
                  ),
                  if (c['hidden'] == true) _badge('Đã ẩn'),
                ],
              ),
              Txt('${c['email']}', size: 13, color: C.g400),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Txt('${c['body']}'),
              ),
              _button(
                c['hidden'] == true ? 'Hiện lại bình luận' : 'Ẩn bình luận',
                () => _moderate(c),
              ),
            ],
          ),
        ),
      if (_list.isEmpty && !_busy) _empty('Chưa có bình luận.'),
    ],
  );

  Widget _audit() => _table(
    ['Thời gian', 'Tài khoản', 'Thao tác', 'Nội dung'],
    [
      for (final a in _list)
        [
          Txt(formatDateTime(a['created_at'] as String?), size: 12),
          Txt('${a['email']}', size: 12),
          Txt(auditLabels[a['action']] ?? '${a['action']}', size: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 210),
            child: Tooltip(
              message: '${a['target_title'] ?? ''}',
              child: Txt('${a['target_title'] ?? ''}', size: 12, lines: 1),
            ),
          ),
        ],
    ],
  );
}
