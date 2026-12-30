import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/nav.dart';
import '../core/theme.dart';
import '../models.dart';
import '../services/services.dart';
import '../services/translation_service.dart';
import '../widgets/app_page.dart';
import '../widgets/common.dart';
import '../widgets/manga_card.dart';
import '../widgets/net_image.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Manga> _mangas = [];
  bool _loading = true, _opening = false;
  String _readError = '';
  int _slide = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _mangas = await app.manga.all();
    } on ApiException {
      _mangas = [];
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _slide = 0;
    });
    _start();
  }

  int get _count => min(5, _mangas.length);

  void _start() {
    _timer?.cancel();
    if (_count == 0) return;
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (TickerMode.valuesOf(context).enabled) _select(_slide + 1);
    });
  }

  void _select(int i) => setState(() => _slide = (i + _count) % _count);

  Future<void> _read(Manga manga) async {
    setState(() {
      _opening = true;
      _readError = '';
    });
    String error = '';
    String? first;
    try {
      first = (await app.manga.manga(manga.id)).sortedChapters.firstOrNull?.id;
      if (first == null) error = 'Truyện này chưa có chương.';
    } on ApiException {
      error = 'Không thể mở chương. Vui lòng thử lại.';
    }
    if (!mounted) return;
    setState(() {
      _opening = false;
      _readError = error;
    });
    if (first != null) context.openChapter(manga.id, first);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _mangas.isEmpty) {
      return AppPage(
        slivers: [
          SliverToBoxAdapter(
            child: _loading
                ? PageState.loading('Đang tải truyện…')
                : PageState(
                    children: [
                      SvgPicture.asset(
                        'assets/images/not_found.svg',
                        width: 160,
                      ),
                      Txt(
                        context.tr('Chưa tải được danh sách truyện.'),
                        color: C.muted,
                      ),
                      PillButton(context.tr('Thử lại'), onPressed: _load),
                    ],
                  ),
          ),
        ],
      );
    }
    final pad = context.phone ? 8.0 : (context.compact ? 16.0 : 32.0);
    return AppPage(
      bleed: true,
      slivers: [
        SliverToBoxAdapter(child: _hero(context)),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(pad, 0, pad, context.phone ? 24 : 48),
          sliver: SliverMainAxisGroup(
            slivers: [
              if (_readError.isNotEmpty)
                SliverToBoxAdapter(
                  child: Txt(
                    context.tr(_readError),
                    color: C.sakura,
                    align: TextAlign.center,
                  ),
                ),
              SliverToBoxAdapter(child: _hot(context)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: context.phone ? 24 : 30),
                  child: SakuraTitle(context.tr('Mới cập nhật')),
                ),
              ),
              MangaGrid(_mangas),
            ],
          ),
        ),
      ],
    );
  }

  Widget _hero(BuildContext context) {
    final compact = context.compact, width = context.screenWidth;
    final manga = _mangas[_slide];
    final backdrop = Positioned.fill(
      child: Opacity(
        opacity: .7,
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: 20,
            sigmaY: 20,
            tileMode: TileMode.clamp,
          ),
          child: NetImage(manga.cover, onError: (_) => const SizedBox()),
        ),
      ),
    );
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _arrow('‹', 'Truyện trước', _slide - 1),
        for (var i = 0; i < _count; i++)
          Semantics(
            button: true,
            selected: i == _slide,
            label: 'Xem ${_mangas[i].title}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _select(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 12,
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: i == _slide ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i == _slide ? C.sakura : C.white(.31),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ),
          ),
        _arrow('›', 'Truyện tiếp theo', _slide + 1),
      ],
    );
    return MouseRegion(
      onEnter: (_) => _timer?.cancel(),
      onExit: (_) => _start(),
      child: ClipRect(
        child: compact
            ? _smallHero(context, manga, backdrop, controls)
            : SizedBox(
                height: max(460, min(width * .34, 620)),
                child: Stack(
                  children: [
                    backdrop,
                    Positioned.fill(
                      child: Center(
                        child: InkWell(
                          onTap: () => context.open('/comic/${manga.id}'),
                          child: NetImage(manga.cover, fit: BoxFit.fitHeight),
                        ),
                      ),
                    ),
                    const Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Color(0xe6111319),
                                Color(0x33111319),
                                Color(0x66111319),
                              ],
                              stops: [0, .65, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [C.page, Color(0x00111319)],
                              stops: [0, .6],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: width * .07,
                      bottom: 70,
                      width: min(570, width * .86),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _info(context, manga, 38, 14, 4),
                          _readButton(context, manga),
                        ],
                      ),
                    ),
                    Positioned(right: width * .07, bottom: 18, child: controls),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _smallHero(
    BuildContext context,
    Manga manga,
    Widget backdrop,
    Widget controls,
  ) {
    final phone = context.phone, width = context.screenWidth;
    final inner = width - (phone ? 24 : 32);
    final cover = phone ? inner * .38 : min(180.0, inner * .3);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: phone ? 310 : 340),
      child: Stack(
        children: [
          backdrop,
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [C.page, Color(0x66111319)],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              phone ? 12 : 16,
              (phone ? 74 : 78) + MediaQuery.paddingOf(context).top,
              phone ? 12 : 16,
              phone ? 46 : 52,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: phone ? 12 : 20,
              children: [
                SizedBox(
                  width: cover,
                  child: Column(
                    children: [
                      InkWell(
                        onTap: () => context.open('/comic/${manga.id}'),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: NetImage(
                            manga.cover,
                            width: cover,
                            height: cover * 357 / 250,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _readButton(context, manga, small: true),
                    ],
                  ),
                ),
                Expanded(
                  child: _info(
                    context,
                    manga,
                    phone ? 18 : 24,
                    phone ? 12 : 13,
                    phone ? 4 : 5,
                  ),
                ),
              ],
            ),
          ),
          Positioned(right: width * .07, bottom: 4, child: controls),
        ],
      ),
    );
  }

  Widget _arrow(String symbol, String label, int target) => Semantics(
    label: context.tr(label),
    button: true,
    child: InkResponse(
      onTap: () => _select(target),
      radius: 20,
      child: SizedBox(
        width: 32,
        height: 32,
        child: ExcludeSemantics(
          child: Center(child: Txt(symbol, size: 26, height: 1)),
        ),
      ),
    ),
  );

  Widget _readButton(BuildContext context, Manga manga, {bool small = false}) =>
      PillButton(
        context.tr(_opening ? 'Đang mở…' : 'Đọc ngay'),
        icon: Icons.play_arrow_rounded,
        small: small,
        onPressed: _opening ? null : () => _read(manga),
      );

  Widget _info(
    BuildContext context,
    Manga manga,
    double title,
    double body,
    int lines,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      InkWell(
        onTap: () => context.open('/comic/${manga.id}'),
        child: Txt(
          manga.title,
          size: title,
          weight: FontWeight.w500,
          height: 1.3,
        ),
      ),
      const SizedBox(height: 10),
      Txt(manga.author, size: 12, color: C.g300),
      const SizedBox(height: 14),
      Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: const BoxDecoration(
              color: Color(0xbb000000),
              borderRadius: BorderRadius.horizontal(left: Radius.circular(4)),
            ),
            child: Txt(context.tr('HOT'), size: 11, color: C.sakura),
          ),
          Txt(manga.status, size: context.phone ? 11 : 13),
        ],
      ),
      const SizedBox(height: 6),
      Txt(manga.genres, size: 12, color: C.g300),
      const SizedBox(height: 12),
      Txt(
        manga.description,
        size: body,
        height: 1.7,
        lines: lines,
        color: const Color(0xffdedee3),
      ),
      const SizedBox(height: 18),
    ],
  );

  Widget _hot(BuildContext context) {
    final hot = _mangas.take(9).toList();
    final groups = [
      for (var i = 0; i < hot.length; i += 3)
        hot.sublist(i, min(i + 3, hot.length)),
    ];
    final phone = context.phone, gap = phone ? 10.0 : 16.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Txt(context.tr('Hot trong ngày'), size: 17)),
            LinkButton(
              context.tr('Xem tất cả ›'),
              size: 12,
              color: C.muted,
              onPressed: () => context.go('/trending'),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, box) {
            final width = phone
                ? box.maxWidth * .9
                : context.compact
                ? (box.maxWidth - 16) / 2.1
                : (box.maxWidth - 32) / 3.2;
            return DragScroll(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: gap,
                  children: [
                    for (final group in groups)
                      SizedBox(
                        width: width,
                        child: Column(
                          spacing: 8,
                          children: [
                            for (final m in group) _hotCard(context, m),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _hotCard(BuildContext context, Manga m) => InkWell(
    onTap: () => context.open('/comic/${m.id}'),
    borderRadius: BorderRadius.circular(8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 100,
            height: 130,
            child: Stack(
              fit: StackFit.expand,
              children: [
                NetImage(m.cover, width: 100, height: 130),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: 100,
                    padding: const EdgeInsets.fromLTRB(6, 18, 6, 6),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xcc000000)],
                      ),
                    ),
                    child: Txt(
                      m.latestChapter == null
                          ? context.tr(m.status)
                          : context.tr(
                              'Chương ${formatNumber(m.latestChapter!.number)}',
                            ),
                      size: 10,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Txt(
                m.title,
                size: 15.6,
                height: 1.35,
                lines: 2,
                color: const Color(0xffeeeeee),
              ),
              Txt(m.author, size: 12, color: const Color(0xff9a9a9a), lines: 1),
              Txt(m.genres, size: 12, color: const Color(0xff9a9a9a), lines: 1),
              Txt(
                m.description,
                size: 12,
                color: const Color(0xff9a9a9a),
                lines: 2,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Tiêu đề viền hồng với bông hoa quay phía sau.
class SakuraTitle extends StatelessWidget {
  const SakuraTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: context.phone ? 23 : 28,
      fontWeight: FontWeight.w700,
      height: 1.5,
    );
    final label = text.toUpperCase();
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 22),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: -8,
            child: Spin(
              seconds: 6,
              child: Image.asset(
                'assets/images/sakura.png',
                width: 48,
                height: 48,
                fit: BoxFit.contain,
              ),
            ),
          ),
          for (final offset in const [Offset(50, 2), Offset(74, -2)])
            Positioned(
              left: offset.dx,
              bottom: -offset.dy,
              child: const ColoredBox(
                color: C.sakura,
                child: SizedBox(width: 40, height: 3),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Stack(
              children: [
                Text(label, style: style.copyWith(color: Colors.white)),
                ExcludeSemantics(
                  child: Text(
                    label,
                    style: style.copyWith(
                      foreground: Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 1
                        ..color = C.sakura,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
