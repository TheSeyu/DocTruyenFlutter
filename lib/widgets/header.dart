import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/icons.dart';
import '../core/nav.dart';
import '../core/theme.dart';
import '../models.dart';
import '../services/services.dart';
import '../services/translation_service.dart';
import 'ai_recommender.dart';
import 'app_page.dart';
import 'common.dart';
import 'net_image.dart';

/// Thanh trên cùng kèm gợi ý tìm kiếm và hộp thông báo nổi bên dưới.
class Header extends StatefulWidget {
  const Header({super.key, required this.onMenu});
  final VoidCallback onMenu;
  @override
  State<Header> createState() => HeaderState();
}

class HeaderState extends State<Header> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  final _searchLink = LayerLink();
  List<Manga> _results = [];
  bool _mobileSearch = false, _notices = false, _started = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final uri = context.location;
    if (uri.path == '/search' && !context.compact) {
      _query.text = uri.queryParameters['q'] ?? '';
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  void dismiss() {
    _focus.unfocus();
    setState(() => _notices = false);
    if (_mobileSearch) _closeMobile();
  }

  void _closeMobile() {
    _debounce?.cancel();
    _query.clear();
    setState(() {
      _mobileSearch = false;
      _results = [];
    });
  }

  void _changed(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180), () async {
      List<Manga> found;
      try {
        found = await app.manga.search(value);
      } on ApiException {
        found = [];
      }
      if (mounted && _query.text == value) {
        setState(() => _results = found.take(6).toList());
      }
    });
  }

  void _submit() {
    final q = _query.text.trim();
    if (q.isEmpty) return;
    _focus.unfocus();
    _debounce?.cancel();
    final target = Uri(path: '/search', queryParameters: {'q': q}).toString();
    if (_mobileSearch) _closeMobile();
    context.go(target);
  }

  void _select(Manga manga) {
    _focus.unfocus();
    _closeMobile();
    context.open('/comic/${manga.id}');
  }

  @override
  Widget build(BuildContext context) {
    final compact = context.compact;
    final top = headerHeight + MediaQuery.paddingOf(context).top;
    final mobile = compact && _mobileSearch;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: top,
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Material(
                color: C.page.withValues(alpha: .9),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.screenWidth < 640 ? 12 : 16,
                    ),
                    child: mobile ? _mobileBar(context) : _bar(context),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (mobile && _results.isNotEmpty)
          Positioned.fill(top: top, child: _mobileSuggestions(context)),
        if (!compact && _focus.hasFocus && _results.isNotEmpty)
          Positioned(
            width: 320,
            child: CompositedTransformFollower(
              link: _searchLink,
              targetAnchor: Alignment.bottomLeft,
              offset: const Offset(0, 4),
              child: _desktopSuggestions(context),
            ),
          ),
        if (_notices && !mobile)
          Positioned(
            top: top - 4,
            right: context.screenWidth < 640 ? 12 : 56,
            width: context.screenWidth < 640 ? 300 : 340,
            child: _noticeBox(context),
          ),
      ],
    );
  }

  Widget _icon(
    String path,
    String label,
    VoidCallback onTap, {
    double size = 24,
    double stroke = 1.8,
    bool dot = false,
  }) => IconButton(
    onPressed: onTap,
    tooltip: context.tr(label),
    constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    // Đủ chỗ cho nút AI trên điện thoại hẹp.
    style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
    icon: Badge(
      isLabelVisible: dot,
      smallSize: 8,
      backgroundColor: C.sakura,
      child: LineIcon(path, size: size, stroke: stroke, color: C.g300),
    ),
  );

  Widget _bar(BuildContext context) {
    final wide = context.screenWidth >= 640;
    return Row(
      children: [
        _icon(I.menu, 'Mở menu', widget.onMenu),
        const SizedBox(width: 4),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              onTap: () => context.go('/'),
              borderRadius: BorderRadius.circular(20),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  ClipOval(
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 40,
                      height: 40,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const Flexible(
                    child: Text(
                      'Raiku',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: TextStyle(
                        fontFamily: 'Caveat',
                        fontSize: 25,
                        letterSpacing: .6,
                        color: C.sakura,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!context.compact)
          CompositedTransformTarget(
            link: _searchLink,
            child: SizedBox(
              width: 320,
              height: 38,
              child: _searchField(context),
            ),
          )
        else
          _icon(
            I.search,
            'Tìm kiếm',
            () {
              setState(() {
                _mobileSearch = true;
                _notices = false;
              });
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _focus.requestFocus(),
              );
            },
            size: 20,
            stroke: 2,
          ),
        if (!context.compact) const SizedBox(width: 8),
        const AiButton(),
        if (wide) const SizedBox(width: 4),
        if (wide) ...[
          _icon(I.heart, 'Yêu thích', () => context.go('/follow'), stroke: 1.5),
          _icon(
            I.history,
            'Lịch sử',
            () => context.go('/history'),
            stroke: 1.5,
          ),
        ],
        ListenableBuilder(
          listenable: app.notices,
          builder: (context, _) => _icon(
            I.bell,
            'Thông báo',
            () {
              setState(() => _notices = !_notices);
              if (_notices) unawaited(app.notices.refresh());
            },
            size: 20,
            dot: app.notices.unread > 0,
          ),
        ),
        ListenableBuilder(
          listenable: app.auth,
          builder: (context, _) => app.auth.isLoggedIn
              ? IconButton(
                  tooltip: context.tr('Tài khoản'),
                  style: const ButtonStyle(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => context.go('/account'),
                  constraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 40,
                  ),
                  padding: const EdgeInsets.all(6),
                  icon: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: C.sakura),
                    ),
                    child: ClipOval(
                      child: NetImage(
                        app.auth.user!.avatarUrl.isEmpty
                            ? '/assets/avatar_login.webp'
                            : app.auth.user!.avatarUrl,
                        width: 26,
                        height: 26,
                      ),
                    ),
                  ),
                )
              : _icon(
                  I.user,
                  'Tài khoản',
                  () => context.go('/account'),
                  size: 28,
                  stroke: 1.6,
                ),
        ),
      ],
    );
  }

  Widget _searchField(BuildContext context, {bool mobile = false}) => TextField(
    controller: _query,
    focusNode: _focus,
    onChanged: _changed,
    onSubmitted: (_) => _submit(),
    textInputAction: TextInputAction.search,
    style: const TextStyle(fontSize: 14, color: Color(0xffe5e7eb)),
    decoration: inputBox(
      hint: context.tr(
        mobile ? 'Tìm kiếm truyện tranh...' : 'Tìm kiếm truyện...',
      ),
      fill: mobile ? C.input : Colors.transparent,
      radius: 30,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      suffix: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mobile && _query.text.isNotEmpty)
            IconButton(
              tooltip: context.tr('Xóa'),
              icon: const LineIcon(I.close, size: 16, stroke: 2, color: C.g400),
              onPressed: () {
                _query.clear();
                setState(() => _results = []);
              },
            ),
          IconButton(
            tooltip: context.tr('Tìm kiếm'),
            icon: const LineIcon(I.search, size: 16, stroke: 2, color: C.g400),
            onPressed: _submit,
          ),
        ],
      ),
    ),
  );

  Widget _mobileBar(BuildContext context) => Row(
    children: [
      _icon(I.back, 'Đóng tìm kiếm', _closeMobile, stroke: 2),
      const SizedBox(width: 8),
      Expanded(
        child: SizedBox(height: 38, child: _searchField(context, mobile: true)),
      ),
    ],
  );

  Widget _mobileSuggestions(BuildContext context) => Material(
    color: C.page.withValues(alpha: .97),
    child: ListView(
      primary: false,
      padding: const EdgeInsets.all(16),
      children: [
        Txt(
          context.tr('Kết quả gợi ý').toUpperCase(),
          size: 12,
          color: C.g400,
          weight: FontWeight.w600,
        ),
        const SizedBox(height: 12),
        for (final m in _results)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: C.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: C.white(.05)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _select(m),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    spacing: 12,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: NetImage(m.cover, width: 48, height: 64),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Txt(
                              m.title,
                              size: 14,
                              weight: FontWeight.w700,
                              lines: 1,
                            ),
                            Txt(m.genres, size: 12, color: C.sakura),
                            Txt(m.author, size: 12, color: C.g400, lines: 1),
                          ],
                        ),
                      ),
                      const LineIcon(I.chevron, size: 16, color: C.g500),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _desktopSuggestions(BuildContext context) => TextFieldTapRegion(
    child: _panel(
      padding: 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Txt(context.tr('Gợi ý tìm kiếm'), size: 12, color: C.g400),
          ),
          Flexible(
            child: ListView(
              primary: false,
              shrinkWrap: true,
              children: [
                for (final m in _results)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _select(m),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        spacing: 12,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: NetImage(m.cover, width: 40, height: 56),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Txt(
                                  m.title,
                                  size: 14,
                                  weight: FontWeight.w600,
                                  lines: 1,
                                ),
                                Txt(
                                  m.author,
                                  size: 12,
                                  color: C.g400,
                                  lines: 1,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _panel({required Widget child, required double padding}) => Material(
    color: C.card,
    elevation: 16,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: C.white(.1)),
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 420),
      child: Padding(padding: EdgeInsets.all(padding), child: child),
    ),
  );

  Widget _noticeBox(BuildContext context) => ListenableBuilder(
    listenable: app.notices,
    builder: (context, _) {
      final n = app.notices;
      return _panel(
        padding: 16,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Txt(context.tr('Thông báo'), size: 14, weight: FontWeight.w700),
                const SizedBox(width: 8),
                if (n.unread > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: C.sakura,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Txt(
                      '${n.unread}',
                      size: 10,
                      weight: FontWeight.w700,
                    ),
                  ),
                const Spacer(),
                LinkButton(
                  context.tr('Đã đọc hết'),
                  size: 11,
                  color: C.sakura,
                  onPressed: () => n.markRead([
                    for (final x in n.items)
                      if (!x.read) x.id,
                  ]),
                ),
              ],
            ),
            Divider(color: C.white(.1), height: 8),
            if (n.items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Txt(
                  context.tr(
                    app.auth.isLoggedIn
                        ? 'Chưa có chương mới từ truyện bạn theo dõi.'
                        : 'Đăng nhập để nhận thông báo chương mới.',
                  ),
                  size: 14,
                  color: C.g400,
                ),
              ),
            if (n.error.isNotEmpty)
              Txt(context.tr(n.error), size: 12, color: C.sakura),
            Flexible(
              child: ListView.separated(
                primary: false,
                shrinkWrap: true,
                itemCount: n.items.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, color: C.white(.05)),
                itemBuilder: (context, i) {
                  final x = n.items[i];
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      unawaited(n.markRead([x.id]));
                      setState(() => _notices = false);
                      context.openChapter(x.mangaId, x.id);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Txt(
                                  x.title,
                                  size: 12,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              Txt(formatShort(x.time), size: 10, color: C.g500),
                            ],
                          ),
                          Txt(x.desc, size: 12, color: C.g300),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}
