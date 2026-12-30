import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../core/nav.dart';
import '../core/platform.dart';
import '../core/theme.dart';
import '../models.dart';
import '../services/services.dart';
import '../services/settings_service.dart';
import '../services/translation_service.dart';
import '../widgets/common.dart';
import '../widgets/net_image.dart';

class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.mangaId,
    required this.chapterId,
    this.offline = false,
  });
  final String mangaId, chapterId;
  final bool offline;
  @override
  State<ReaderPage> createState() => ReaderPageState();
}

class ReaderPageState extends State<ReaderPage> {
  final _scroll = ScrollController();
  final _pageField = TextEditingController(text: '1');
  final _pageFocus = FocusNode();
  late final AppLifecycleListener _lifecycle;
  Manga? _manga;
  ChapterDetail? _chapter;
  List<Chapter> _chapters = [];
  bool _loading = true, _tools = true, _settings = false;
  String _error = '';
  Timer? _saveTimer, _autoTimer;

  /// Trang đang đọc và trang làm mốc: danh sách dọc mở ra từ trang mốc nên
  /// nhảy tới trang bất kỳ không cần biết trước chiều cao ảnh.
  int page = 0;
  int _anchor = 0;
  List<GlobalKey> _keys = [];
  final _ratios = <int, double>{};

  ReaderPrefs get _prefs => app.settings.value;
  bool get _vertical => _prefs.mode == 'vertical';
  List<String> get _pages => _chapter?.images ?? const [];
  int get _index => _chapters.indexWhere((c) => c.id == widget.chapterId);
  Chapter? get _previous => _index > 0 ? _chapters[_index - 1] : null;
  Chapter? get _next => _index >= 0 && _index + 1 < _chapters.length
      ? _chapters[_index + 1]
      : null;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _save();
        _stopAuto();
      },
    );
    _load();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _saveTimer?.cancel();
    final item = _progress();
    // Cây widget đang khóa nên lưu ngay sau khi tháo trang.
    if (item != null) scheduleMicrotask(() => app.library.saveHistory(item));
    unawaited(exitFullscreen());
    _lifecycle.dispose();
    _scroll.dispose();
    _pageField.dispose();
    _pageFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    Manga? manga;
    ChapterDetail? chapter;
    if (widget.offline) {
      manga = app.offline.manga(widget.mangaId);
      chapter = app.offline.chapter(widget.mangaId, widget.chapterId);
    } else {
      try {
        (manga, chapter) = await (
          app.manga.manga(widget.mangaId),
          app.manga.chapter(widget.mangaId, widget.chapterId),
        ).wait;
      } on ParallelWaitError {
        manga = null;
      }
    }
    if (!mounted) return;
    if (manga == null || chapter == null) {
      setState(() {
        _loading = false;
        _error = 'Không tải được chương. Nếu mất mạng, hãy mở chương đã tải trong thư viện offline.';
      });
      return;
    }
    final last = app.library.lastRead(manga.id);
    setState(() {
      _manga = manga;
      _chapter = chapter;
      _chapters = manga!.sortedChapters;
      _keys = List.generate(_pages.length, (_) => GlobalKey());
      page = last?.chapterId == chapter!.id
          ? last!.page.clamp(0, max(0, _pages.length - 1))
          : 0;
      _anchor = page;
      _pageField.text = '${page + 1}';
      _loading = false;
    });
    unawaited(app.library.recordRead(manga.id, chapter.id));
    _save();
  }

  HistoryItem? _progress() {
    final manga = _manga, chapter = _chapter;
    if (manga == null || chapter == null) return null;
    return HistoryItem(
      mangaId: manga.id,
      mangaTitle: manga.title,
      coverUrl: manga.cover,
      chapterId: chapter.id,
      chapterTitle: chapter.label,
      readAt: DateTime.now().toUtc().toIso8601String(),
      page: page,
    );
  }

  void _save() {
    _saveTimer?.cancel();
    if (_progress() case final item?) app.library.saveHistory(item);
  }

  void _pageChanged(int value) {
    page = value;
    if (!_pageFocus.hasFocus) _pageField.text = '${value + 1}';
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), _save);
  }

  void setPage(int value) {
    if (_pages.isEmpty) return;
    setState(() {
      _pageChanged(value.clamp(0, _pages.length - 1));
      _pageField.text = '${page + 1}';
      _anchor = page;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void movePage(int delta) {
    final next = page + delta * _prefs.step;
    if (next >= _pages.length) {
      if (_prefs.autoNext && _next != null) _open(_next!.id);
      return;
    }
    setPage(next);
  }

  void _open(String chapterId) {
    _stopAuto();
    context.pushReplacementOrGo(
      chapterPath(widget.mangaId, chapterId, offline: widget.offline),
    );
  }

  bool _tracking = false;

  /// Vị trí ảnh chỉ đúng sau khi khung hình mới được dựng xong.
  void _scheduleTrack() {
    if (_tracking) return;
    _tracking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tracking = false;
      if (mounted) _track();
    });
  }

  void _track() {
    if (!_vertical) return;
    int? current;
    for (var i = 0; i < _keys.length; i++) {
      final box = _keys[i].currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) continue;
      if (box.size.height > 0) _ratios[i] = box.size.width / box.size.height;
      final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
      if (current == null && bottom > 120) current = i;
    }
    if (current != null && current != page) {
      final value = current;
      setState(() => _pageChanged(value));
    }
  }

  void _toggleAuto() {
    if (_autoTimer != null) return _stopAuto();
    setState(
      () => _autoTimer = Timer.periodic(const Duration(milliseconds: 30), (_) {
        if (!_scroll.hasClients) return;
        final end = _scroll.position.maxScrollExtent;
        _scroll.jumpTo(min(_scroll.offset + 2, end));
        if (_scroll.offset < end - 2) return;
        _stopAuto();
        if (_prefs.autoNext && _next != null) _open(_next!.id);
      }),
    );
  }

  void _stopAuto() {
    if (_autoTimer == null) return;
    _autoTimer!.cancel();
    _autoTimer = null;
    if (mounted) setState(() {});
  }

  void _setMode(String mode) {
    _stopAuto();
    app.settings.update({'mode': mode});
    setState(() => _anchor = page);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent || _pageFocus.hasFocus) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isAltPressed || keys.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final forward = _prefs.rtl ? -1 : 1;
    switch (e.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
        movePage(forward);
      case LogicalKeyboardKey.arrowLeft:
        movePage(-forward);
      case LogicalKeyboardKey.escape:
        _stopAuto();
        setState(() {
          _settings = false;
          _tools = true;
        });
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([app.settings, app.offline]),
    builder: (context, _) {
      final safe = MediaQuery.paddingOf(context);
      return PrimaryScrollController(
        controller: _scroll,
        child: Focus(
          autofocus: true,
          onKeyEvent: _onKey,
          child: Scaffold(
            backgroundColor: const Color(0xff090b0f),
            body: Stack(
              children: [
                Positioned.fill(
                  child: _loading
                      ? PageState.loading('Đang tải chương…', factor: 1)
                      : _error.isNotEmpty
                      ? _failure(context)
                      : _vertical
                      ? _verticalView(context, safe)
                      : _pagedView(context, safe),
                ),
                if (_prefs.brightness < 100 && _chapter != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ColoredBox(
                        color: Colors.black.withValues(
                          alpha: 1 - _prefs.brightness / 100,
                        ),
                      ),
                    ),
                  ),
                if (_tools) _topBar(context, safe),
                if (_tools && _chapter != null) _bottomBar(context, safe),
                Positioned(
                  right: 10,
                  bottom: 75 + safe.bottom,
                  child: IconButton(
                    tooltip: context.tr(
                      _tools ? 'Ẩn thanh công cụ' : 'Hiện thanh công cụ',
                    ),
                    onPressed: () => setState(() => _tools = !_tools),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xba252731),
                      minimumSize: const Size(36, 36),
                    ),
                    icon: Icon(
                      _tools ? Icons.expand_more : Icons.expand_less,
                      size: 20,
                    ),
                  ),
                ),
                if (_settings) _settingsPanel(context, safe),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _failure(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: PageState(
      factor: .8,
      children: [
        Txt(context.tr(_error), color: C.muted, align: TextAlign.center),
        LinkButton(
          context.tr('Mở thư viện offline'),
          onPressed: () => context.go('/offline'),
        ),
        LinkButton(
          context.tr('Quay lại truyện'),
          onPressed: () => context.go('/comic/${widget.mangaId}'),
        ),
      ],
    ),
  );

  double _width(BuildContext context) =>
      min(context.screenWidth, _prefs.width * _prefs.zoom / 100);

  Widget _verticalView(BuildContext context, EdgeInsets safe) {
    const center = ValueKey('center');
    final width = _width(context);
    final height = MediaQuery.sizeOf(context).height;
    Widget item(int i) => Center(
      child: SizedBox(
        key: _keys[i],
        width: width,
        child: _ReaderImage(
          url: _pages[i],
          number: i + 1,
          width: width,
          ratio: _ratios[i] ?? 900 / 1300,
        ),
      ),
    );
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) {
        if (n.metrics.axis == Axis.vertical) _scheduleTrack();
        return false;
      },
      child: CustomScrollView(
        key: ValueKey(_anchor),
        primary: true,
        center: center,
        anchor: ((headerSpace + safe.top) / height).clamp(0.0, 1.0),
        slivers: [
          SliverList.builder(
            itemCount: _anchor,
            itemBuilder: (_, i) => item(_anchor - 1 - i),
          ),
          SliverList.builder(
            key: center,
            itemCount: _pages.length - _anchor,
            itemBuilder: (_, i) => item(_anchor + i),
          ),
          SliverToBoxAdapter(child: _end(context, safe)),
        ],
      ),
    );
  }

  static const headerSpace = 58.0;

  Widget _pagedView(BuildContext context, EdgeInsets safe) {
    final width = _width(context);
    final size = MediaQuery.sizeOf(context);
    final spread = _pages.skip(page).take(_prefs.step).toList();
    final each = spread.isEmpty ? width : width / spread.length;
    final height = max(size.height - 160 - safe.vertical, size.height * .5);
    final last = page + _prefs.step >= _pages.length;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => _drag = 0,
      onHorizontalDragUpdate: (d) => _drag += d.delta.dx,
      onHorizontalDragEnd: (_) {
        if (_drag.abs() > 60) {
          movePage((_drag < 0 ? 1 : -1) * (_prefs.rtl ? -1 : 1));
        }
      },
      child: SingleChildScrollView(
        primary: true,
        child: Center(
          child: SizedBox(
            width: width,
            child: Column(
              children: [
                SizedBox(height: headerSpace + safe.top),
                Row(
                  textDirection: _prefs.rtl
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, url) in spread.indexed)
                      _ReaderImage(
                        key: ValueKey(url),
                        url: url,
                        number: page + i + 1,
                        width: each,
                        height: height,
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      LinkButton(
                        context.tr('Trang trước'),
                        size: 14,
                        onPressed: page == 0 ? null : () => movePage(-1),
                      ),
                      Txt('${page + 1} / ${_pages.length}'),
                      LinkButton(
                        context.tr('Trang sau'),
                        size: 14,
                        onPressed: last && !(_prefs.autoNext && _next != null)
                            ? null
                            : () => movePage(1),
                      ),
                    ],
                  ),
                ),
                _end(context, safe),
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _drag = 0;

  Widget _end(BuildContext context, EdgeInsets safe) => Padding(
    padding: EdgeInsets.fromLTRB(32, 32, 32, 122 + safe.bottom),
    child: Column(
      spacing: 20,
      children: [
        if (_pages.isEmpty)
          PageState(
            children: [
              Txt(
                context.tr('Chương này chưa có trang truyện.'),
                color: C.muted,
              ),
            ],
          ),
        Txt('${context.tr('Hết chương')} ${formatNumber(_chapter!.number)}'),
        if (_next case final next?)
          PillButton(
            context.tr('Chương tiếp theo ›'),
            onPressed: () => _open(next.id),
          ),
        LinkButton(
          context.tr('Danh sách chương'),
          size: 14,
          onPressed: () => context.go('/comic/${widget.mangaId}'),
        ),
      ],
    ),
  );

  Widget _bar(Widget child) => ClipRect(
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Material(color: const Color(0xf214161b), child: child),
    ),
  );

  Widget _topBar(BuildContext context, EdgeInsets safe) {
    final phone = context.phone;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: headerSpace + safe.top,
      child: _bar(
        Padding(
          padding: EdgeInsets.fromLTRB(
            phone ? 4 : 12,
            safe.top,
            phone ? 4 : 12,
            0,
          ),
          child: Row(
            spacing: phone ? 6 : 14,
            children: [
              IconButton(
                tooltip: context.tr('Quay lại chi tiết'),
                icon: const Icon(Icons.chevron_left, size: 30),
                onPressed: () => context.go('/comic/${widget.mangaId}'),
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Txt(
                      _manga?.title ?? context.tr('Đang tải…'),
                      size: phone ? 12 : 16,
                      height: 1.3,
                      weight: FontWeight.w700,
                      lines: 1,
                    ),
                    Txt(
                      _chapter?.title ?? '',
                      size: 11,
                      color: C.sakura,
                      lines: 1,
                    ),
                  ],
                ),
              ),
              if (_chapters.isNotEmpty)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: context.screenWidth * .38,
                  ),
                  child: AppSelect(
                    value: widget.chapterId,
                    label: context.tr('Chọn chương'),
                    size: 12,
                    border: true,
                    expanded: context.screenWidth < 700,
                    items: {
                      for (final c in _chapters) c.id: context.tr(c.label),
                    },
                    onChanged: (id) {
                      if (id != widget.chapterId) _open(id);
                    },
                  ),
                ),
              IconButton(
                tooltip: context.tr('Cài đặt trình đọc'),
                icon: const Icon(Icons.settings, size: 20),
                onPressed: () => setState(() => _settings = !_settings),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(BuildContext context, EdgeInsets safe) {
    final phone = context.phone;
    Widget chapterButton(String label, Chapter? target) => TextButton(
      onPressed: target == null ? null : () => _open(target.id),
      style: TextButton.styleFrom(
        backgroundColor: C.white(.04),
        padding: EdgeInsets.symmetric(horizontal: phone ? 6 : 12),
        textStyle: TextStyle(
          fontFamily: 'Poppins',
          fontFamilyFallback: fontFallback,
          fontSize: phone ? 10 : 12,
        ),
      ),
      child: Text(context.tr(label)),
    );
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: _bar(
        Padding(
          padding: EdgeInsets.fromLTRB(4, 8, 4, 8 + safe.bottom),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              spacing: phone ? 4 : 14,
              children: [
                chapterButton('‹ Chương trước', _previous),
                Txt(context.tr('Trang'), size: phone ? 10 : 12),
                SizedBox(
                  width: 48,
                  child: TextField(
                    controller: _pageField,
                    focusNode: _pageFocus,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(fontSize: 12),
                    decoration: inputBox(
                      fill: C.input,
                      radius: 5,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onSubmitted: (v) {
                      final n = int.tryParse(v);
                      n == null
                          ? _pageField.text = '${page + 1}'
                          : setPage(n - 1);
                    },
                  ),
                ),
                Txt('/${_pages.length}', size: phone ? 10 : 12),
                IconButton(
                  tooltip: context.tr('Lên đầu trang'),
                  icon: const Icon(Icons.arrow_upward, size: 16),
                  onPressed: () => setPage(0),
                ),
                chapterButton('Chương tiếp ›', _next),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _settingsPanel(BuildContext context, EdgeInsets safe) {
    final p = _prefs, size = MediaQuery.sizeOf(context);
    Widget select(
      String label,
      String value,
      Map<String, String> items,
      ValueChanged<String> onChanged,
    ) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          Expanded(child: Txt(context.tr(label), size: 13)),
          AppSelect(
            value: value,
            label: context.tr(label),
            size: 12,
            border: true,
            items: {for (final e in items.entries) e.key: context.tr(e.value)},
            onChanged: onChanged,
          ),
        ],
      ),
    );
    Widget slider(
      String label,
      String unit,
      String key,
      int value,
      int min,
      int max,
      int step,
    ) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt('${context.tr(label)} $value$unit', size: 13),
          Slider(
            value: value.toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: (max - min) ~/ step,
            semanticFormatterCallback: (v) => '${v.round()}$unit',
            onChanged: (v) => app.settings.update({key: v.round()}),
          ),
        ],
      ),
    );
    Widget action(String label, VoidCallback? onPressed) => TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: C.white(.04),
        textStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontFamilyFallback: fontFallback,
          fontSize: 12,
        ),
      ),
      child: Text(context.tr(label)),
    );
    return Positioned(
      right: 12,
      top: 65 + safe.top,
      width: min(360, size.width - 24),
      child: Material(
        color: C.card,
        elevation: 20,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: C.white(.12)),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: max(200, size.height - 145 - safe.vertical),
          ),
          child: SingleChildScrollView(
            primary: false,
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt(context.tr('Cài đặt trình đọc'), size: 18),
                select('Chế độ đọc', p.mode, const {
                  'vertical': 'Cuộn dọc',
                  'single': 'Từng trang',
                  'double': 'Hai trang',
                }, _setMode),
                select('Hướng đọc', p.direction, const {
                  'ltr': 'Trái → phải',
                  'rtl': 'Phải → trái',
                }, (v) => app.settings.update({'direction': v})),
                slider('Độ rộng', 'px', 'width', p.width, 320, 1600, 20),
                slider('Thu phóng', '%', 'zoom', p.zoom, 50, 200, 5),
                slider('Độ sáng', '%', 'brightness', p.brightness, 30, 100, 1),
                CheckboxListTile(
                  value: p.autoNext,
                  onChanged: (v) => app.settings.update({'autoNext': v}),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: Txt(
                    context.tr('Tự sang chương khi hết trang'),
                    size: 13,
                  ),
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    action('Toàn màn hình', () async {
                      if (!await toggleFullscreen() && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              context.tr(
                                'Trình duyệt không hỗ trợ toàn màn hình.',
                              ),
                            ),
                          ),
                        );
                      }
                    }),
                    if (_vertical)
                      action(
                        _autoTimer != null ? 'Dừng cuộn' : 'Tự cuộn',
                        _toggleAuto,
                      ),
                    if (_chapter != null && !widget.offline)
                      action(
                        'Tải chương offline',
                        app.offline.busy
                            ? null
                            : () => app.offline.download(_manga!, _chapter!),
                      ),
                    if (app.offline.busy) action('Hủy tải', app.offline.cancel),
                    action('Đã tải xuống', () => context.go('/offline')),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Txt(
                    context.tr(app.offline.progress),
                    size: 12,
                    color: C.sakura,
                  ),
                ),
                LinkButton(
                  context.tr('Đóng'),
                  size: 14,
                  onPressed: () => setState(() => _settings = false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Một trang truyện, có chỗ giữ trước khi tải và nút thử lại khi lỗi.
class _ReaderImage extends StatefulWidget {
  const _ReaderImage({
    super.key,
    required this.url,
    required this.number,
    required this.width,
    this.height,
    this.ratio = 900 / 1300,
  });
  final String url;
  final int number;
  final double width, ratio;
  final double? height;
  @override
  State<_ReaderImage> createState() => _ReaderImageState();
}

class _ReaderImageState extends State<_ReaderImage> {
  int _attempt = 0;
  @override
  Widget build(BuildContext context) => NetImage(
    widget.url,
    key: ValueKey(_attempt),
    width: widget.width,
    height: widget.height,
    fit: widget.height == null ? BoxFit.fitWidth : BoxFit.contain,
    label: '${context.tr('Trang')} ${widget.number}',
    placeholder: SizedBox(
      width: widget.width,
      height: widget.height ?? widget.width / widget.ratio,
    ),
    onError: (context) => SizedBox(
      width: widget.width,
      height: widget.height ?? 160,
      child: Center(
        child: TextButton(
          onPressed: () => setState(() => _attempt++),
          style: TextButton.styleFrom(foregroundColor: C.sakura),
          child: Text(
            '${context.tr('Ảnh trang')} ${widget.number} ${context.tr('chưa tải được — Thử lại')}',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
